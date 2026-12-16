-- SPDX-License-Identifier: MIT
-- SpeedLab - LuCI controller.
--
-- Engines are downloaded once into /usr/share/speedlab/engines and verified
-- with SHA-256 before they run, so later tests reuse the cached copy. The
-- package's postrm removes that directory, so an uninstall leaves nothing
-- behind. A test that was never run has no code on the device.

module("luci.controller.speedlab", package.seeall)

local fs      = require "nixio.fs"
local sys     = require "luci.sys"
local util    = require "luci.util"
local jsonc   = require "luci.jsonc"
local http    = require "luci.http"
local dispatcher = require "luci.dispatcher"

local CORE      = "/usr/bin/speedlab"
local RUN_DIR   = "/tmp/speedlab"
local OUT_DIR   = RUN_DIR .. "/out"
local ENG_DIR   = "/usr/share/speedlab/engines"
local BUSY      = RUN_DIR .. "/busy"
local CURRENT   = RUN_DIR .. "/current"
local CATALOG   = "/usr/share/speedlab/catalog.json"
local EXTRA_DIR = "/etc/speedlab/engines.d"
local REPO      = "balyiyen/luci-app-speedlab"
local UPDATE_CACHE = RUN_DIR .. "/update.json"

local SITE_RE = "^[a-z0-9_%-]+$"

function index()
    entry({"admin", "services", "speedlab"},
          template("speedlab/main"), _("⚡ SpeedLab"), 60).dependent = false

    entry({"admin", "services", "speedlab", "api"},
          call("action_api")).leaf = true
end

local function tonum(v)
    if v == nil or v == "" then return nil end
    local n = tonumber(v)
    if n == nil then return nil end
    return n
end

local function read_json(path)
    local raw = fs.readfile(path)
    if not raw or raw == "" then return nil end
    local ok, obj = pcall(jsonc.parse, raw)
    if ok then return obj end
    return nil
end

-- Returns base URL and a flat list of engines from the shipped catalog plus
-- any drop-in files in /etc/speedlab/engines.d/.
function load_catalog()
    local base = nil
    local engines = {}
    local seen = {}

    local function add(list)
        for _, e in ipairs(list or {}) do
            local id = tostring(e.id or "")
            if id:match(SITE_RE) and not seen[id] then
                local entry_ = {
                    id    = id,
                    name  = tostring(e.name or id),
                    group = tostring(e.group or "general"),
                    color = tostring(e.color or "#3498db"),
                    desc  = tostring(e.desc or ""),
                    path  = tostring(e.path or ("engines/" .. id .. ".sh")),
                    sha256 = tostring(e.sha256 or ""),
                    size  = tonum(e.size) or 0
                }
                seen[id] = true
                engines[#engines + 1] = entry_
            end
        end
    end

    local main = read_json(CATALOG)
    if main then
        base = main.base
        add(main.engines)
    end

    local extra = sys.exec("ls " .. util.shellquote(EXTRA_DIR) .. "/*.json 2>/dev/null")
    if extra then
        for path in extra:gmatch("[^\n]+") do
            local doc = read_json(path)
            if doc then
                if doc.base and doc.base ~= "" and (not base or base == "") then
                    base = doc.base
                end
                add(doc.engines)
            end
        end
    end

    local uci = require("luci.model.uci").cursor()
    local ub = uci:get("speedlab", "main", "engine_base")
    if ub and ub ~= "" then base = ub end

    if base and base:sub(-1) ~= "/" then base = base .. "/" end

    for _, e in ipairs(engines) do
        e.installed = fs.access(ENG_DIR .. "/" .. e.id .. ".sh")
    end

    return { base = base, engines = engines }
end

local function engine_by_id(id)
    local cat = load_catalog()
    for _, e in ipairs(cat.engines) do
        if e.id == id then return e, cat.base end
    end
    return nil
end

local function pid_alive(pid)
    if not pid or tonumber(pid) == nil then return false end
    return sys.call("kill -0 " .. tostring(pid) .. " 2>/dev/null") == 0
end

local function current_id()
    local id = (fs.readfile(CURRENT) or ""):match("([a-z0-9_%-]+)")
    return id
end

function is_busy()
    if not fs.access(BUSY) then return nil end

    local raw = fs.readfile(BUSY) or ""
    local id = raw:match("^([a-z0-9_%-]+)")
    local started = tonum(raw:match(":(%d+)$"))

    if not id then
        fs.unlink(BUSY)
        return nil
    end

    if fs.access(OUT_DIR .. "/" .. id .. ".pid") then
        local pid = (fs.readfile(OUT_DIR .. "/" .. id .. ".pid") or ""):match("%d+")
        if pid_alive(pid) then return id end
    end

    if started then
        local age = os.time() - started
        if age > 180 then
            fs.unlink(BUSY)
            return nil
        end
        -- Give the engine time to fetch and write its pid file.
        if age < 30 then return id end
        fs.unlink(BUSY)
        return nil
    end

    fs.unlink(BUSY)
    return nil
end

local function parse_out(id)
    local raw = fs.readfile(OUT_DIR .. "/" .. id .. ".out")
    if not raw or raw == "" then return nil end

    local t = {}
    for k, v in raw:gmatch("([%w_]+)=([^\n]*)") do
        t[k] = v
    end
    return t
end

-- curl's progress meter goes to stderr ("Dload/Upload ... current speed").
-- Read the last complete line of the engine's stderr and report the current
-- throughput, so the gauge shows real numbers instead of a fake sweep.
local function meter_bytes(v)
    local n, suf = tostring(v or ""):match("^(%d+%.?%d*)([kMG]?)$")
    if not n then return nil end
    n = tonumber(n)
    if suf == "k" then return n * 1024 end
    if suf == "M" then return n * 1048576 end
    if suf == "G" then return n * 1073741824 end
    return n
end

local function live_speed(id)
    local raw = fs.readfile(OUT_DIR .. "/" .. id .. ".err")
    if not raw or raw == "" then return nil end

    local last
    for line in raw:gmatch("[^\r\n]+") do last = line end
    if not last then return nil end

    local f = {}
    for w in last:gmatch("%S+") do f[#f + 1] = w end

    -- Reject headers and error lines: a meter line starts with a percentage.
    if #f < 8 or not f[1]:match("^%d+$") then return nil end

    local cur = meter_bytes(f[#f])
    if not cur then return nil end

    local xferd = meter_bytes(f[6]) or 0
    local avg   = meter_bytes(xferd > 0 and f[8] or f[7]) or 0

    return {
        speed    = math.floor(cur * 8 / 1000000 + 0.5),  -- Mbps (integer)
        avg      = math.floor(avg * 8 / 1000000 + 0.5),
        phase    = (xferd > 0) and "ul" or "dl",
        received = meter_bytes(f[4]) or 0
    }
end

local function result_payload(id, t)
    local r = {
        status  = (t.ok == "1") and "ok" or "err",
        id      = id,
        site    = t.site or id,
        started = tonum(t.started),
        ping    = tonum(t.ping),
        server  = t.server
    }

    r.dl = {
        mbps  = tonum(t.dl_mbps),
        size  = tonum(t.dl_size) or 0,
        ttfb  = tonum(t.dl_ttfb),
        total = tonum(t.dl_total),
        http  = tonum(t.dl_http) or 0,
        small = (t.dl_small == "1")
    }

    r.ul = {
        mbps  = tonum(t.ul_mbps),
        sent  = tonum(t.ul_sent) or 0,
        total = tonum(t.ul_total),
        http  = tonum(t.ul_http) or 0,
        tries = tonum(t.ul_tries) or 1,
        ok    = (t.ul_ok == "1")
    }

    if r.status == "err" then
        r.msg = t.err or "Test failed."
    end

    return r
end

local function status_payload()
    local id = is_busy()
    if id then
        return { status = "running", id = id, live = live_speed(id) }
    end

    id = current_id()
    if not id then
        return { status = "idle" }
    end

    local t = parse_out(id)
    if not t then
        return { status = "idle" }
    end

    return result_payload(id, t)
end

local function check_token()
    local token = http.formvalue("token") or ""
    return token ~= "" and token == (dispatcher.context.authtoken or "")
end

-- --- self-update ---------------------------------------------------------
-- The installed version is read from the package database; the newest
-- published tag comes from GitHub. Versions are compared numerically so
-- v1.0.10 is newer than v1.0.9 and the "-r1" release suffix is ignored.

local function installed_version()
    local raw = fs.readfile("/usr/lib/opkg/info/luci-app-speedlab.control")
    if raw then
        local v = raw:match("\nVersion:%s*([^\n]+)")
        if v then return util.trim(v) end
    end

    raw = fs.readfile("/lib/apk/db/installed")
    if raw then
        local wanted = false
        for line in raw:gmatch("[^\n]+") do
            local p = line:match("^P:(.+)$")
            if p then
                wanted = (util.trim(p) == "luci-app-speedlab")
            elseif wanted then
                local v = line:match("^V:(.+)$")
                if v then return util.trim(v) end
            end
        end
    end

    return nil
end

local function ver_parts(v)
    local s = tostring(v or ""):match("^[vV]?([%d%.]+)") or "0"
    local t = {}
    for n in s:gmatch("%d+") do t[#t + 1] = tonumber(n) end
    return t
end

local function ver_cmp(a, b)
    local x, y = ver_parts(a), ver_parts(b)
    for i = 1, math.max(#x, #y) do
        local xi, yi = x[i] or 0, y[i] or 0
        if xi ~= yi then return (xi > yi) and 1 or -1 end
    end
    return 0
end

-- All published tags, newest version first. Cached for fifteen minutes so the
-- automatic check on page load does not burn GitHub's anonymous rate limit;
-- pressing the button asks for a fresh fetch (force) so a release published in
-- the meantime shows up immediately.
local function remote_tags(force)
    local cache = read_json(UPDATE_CACHE)
    if not force and cache and cache.ts and cache.tags and (os.time() - tonumber(cache.ts) or 0) < 900 then
        return cache.tags
    end

    local out = sys.exec("curl -fsSL --connect-timeout 6 --max-time 12 " ..
        "-H 'User-Agent: luci-app-speedlab' " ..
        "'https://api.github.com/repos/" .. REPO .. "/releases?per_page=30' 2>/dev/null")

    local tags = {}
    local ok = false
    local pos = 1
    while out and out ~= "" do
        local s, e, tag = out:find('"tag_name"%s*:%s*"([^"]+)"', pos)
        if not s then break end
        local nxt = out:find('"tag_name"', e + 1) or (#out + 1)
        local chunk = out:sub(e, nxt)
        if not chunk:find('"prerelease"%s*:%s*true') and not chunk:find('"draft"%s*:%s*true') then
            tags[#tags + 1] = tag
            ok = true
        end
        pos = nxt
    end

    if not ok then return nil end

    sys.call("mkdir -p " .. util.shellquote(RUN_DIR))
    fs.writefile(UPDATE_CACHE, jsonc.stringify({ ts = os.time(), tags = tags }))

    return tags
end

local function newest_tag(tags)
    local best = nil
    for _, tag in ipairs(tags or {}) do
        if not best or ver_cmp(tag, best) > 0 then best = tag end
    end
    return best
end

local function fetch_engine(e, base)
    -- Engines are kept on persistent storage, so check the cached copy
    -- against the catalog checksum first; only a new or changed engine is
    -- downloaded again.
    local cached = sys.call(string.format("%s verify %s %s >/dev/null 2>&1",
        CORE, util.shellquote(e.id), util.shellquote(e.sha256))) == 0
    if cached then return true end
    if not base or base == "" then return false, "No engine base URL configured." end

    local url = base .. e.path
    local out = sys.exec(string.format("%s fetch %s %s %s 2>&1",
        CORE, util.shellquote(e.id), util.shellquote(url), util.shellquote(e.sha256)))

    if out and out:find("ok=1", 1, true) then
        return true
    end

    local msg = (out or ""):match("err=([^\n]+)")
    return false, msg or "Engine download failed."
end

local function start_engine(id)
    local e, base = engine_by_id(id)
    if not e then return false, "Unknown test." end

    if not fs.access(CORE) then
        return false, "SpeedLab core is missing (/usr/bin/speedlab)."
    end

    if not fs.access(RUN_DIR) then
        fs.mkdirr(RUN_DIR)
    end
    fs.writefile(BUSY, id .. ":" .. os.time())

    local ok, msg = fetch_engine(e, base)
    if not ok then
        fs.unlink(BUSY)
        return false, msg
    end

    fs.writefile(BUSY, id .. ":" .. os.time())
    fs.writefile(CURRENT, id)
    fs.unlink(OUT_DIR .. "/" .. id .. ".out")

    local detach = ""
    if sys.call("command -v setsid >/dev/null 2>&1") == 0 then
        detach = "setsid "
    end

    local rc = sys.call(string.format(
        "( %s%s run %s </dev/null >/dev/null 2>&1 & ) >/dev/null 2>&1",
        detach, CORE, util.shellquote(id)))

    if rc ~= 0 then
        fs.unlink(BUSY)
        return false, "Could not start the test."
    end

    return true
end

function action_api()
    http.prepare_content("application/json")

    if http.getenv("REQUEST_METHOD") ~= "POST" then
        http.status(405, "Method Not Allowed")
        http.write_json({ status = "err", msg = "POST only." })
        return
    end

    if not check_token() then
        http.status(403, "Forbidden")
        http.write_json({ status = "err", msg = "CSRF token mismatch, reload the page." })
        return
    end

    local op = http.formvalue("op") or ""

    if op == "status" then
        http.write_json(status_payload())
        return
    end

    if op == "catalog" then
        local cat = load_catalog()
        local list = {}
        for _, e in ipairs(cat.engines) do
            list[#list + 1] = {
                id = e.id, name = e.name, group = e.group, color = e.color,
                desc = e.desc, size = e.size, installed = e.installed
            }
        end
        http.write_json({ status = "ok", engines = list, base = cat.base })
        return
    end

    if op == "clean" then
        sys.call(CORE .. " clean >/dev/null 2>&1")
        http.write_json({ status = "ok" })
        return
    end

    if op == "updatecheck" then
        local cur  = installed_version()
        local tags = remote_tags(http.formvalue("force") == "1")
        local best = newest_tag(tags)
        local has  = (best and cur and ver_cmp(best, cur) > 0) and true or false
        http.write_json({
            status     = "ok",
            current    = cur,
            latest     = best,
            has_update = has,
            offline    = (tags == nil)
        })
        return
    end

    if op == "update" then
        if is_busy() then
            http.write_json({ status = "err", msg = "busy" })
            return
        end

        local cur  = installed_version()
        local best = newest_tag(remote_tags(true))
        if not best or not best:match("^v?%d[%w%.%-]*$") or not cur or ver_cmp(best, cur) <= 0 then
            http.write_json({ status = "err", msg = "latest" })
            return
        end

        local apk   = (sys.call("command -v apk >/dev/null 2>&1") == 0)
        local asset = apk and "luci-app-speedlab.apk" or "luci-app-speedlab.ipk"
        local file  = "/tmp/speedlab-update." .. (apk and "apk" or "ipk")
        local url   = string.format("https://github.com/%s/releases/download/%s/%s",
                                    REPO, best, asset)

        fs.unlink(file)
        sys.call(string.format(
            "curl -fSL --connect-timeout 8 --max-time 60 -o %s %s >/dev/null 2>&1",
            util.shellquote(file), util.shellquote(url)))

        local size = 0
        local ok, st = pcall(fs.stat, file)
        if ok and st then size = tonumber(st.size) or 0 end

        if size < 4000 then
            fs.unlink(file)
            http.write_json({ status = "err", msg = "download" })
            return
        end

        local install
        if apk then
            install = string.format("apk add --allow-untrusted %s", util.shellquote(file))
        else
            install = string.format("opkg install %s", util.shellquote(file))
        end

        -- Drop the RAM copy of results/state. Cached engines live on
        -- persistent storage now; the new catalog's checksums decide whether
        -- any of them needs a fresh download on the next run.
        local job = install .. " >/tmp/speedlab-update.log 2>&1; " ..
            "rm -rf /tmp/speedlab/out /tmp/speedlab/current /tmp/speedlab/busy; " ..
            "rm -f " .. util.shellquote(file)

        local detach = ""
        if sys.call("command -v setsid >/dev/null 2>&1") == 0 then
            detach = "setsid "
        end
        sys.call(string.format("( %ssh -c %s >/dev/null 2>&1 & ) >/dev/null 2>&1",
            detach, util.shellquote("sleep 3; " .. job)))

        http.write_json({ status = "ok", version = best })
        return
    end

    -- One-click install of the official Ookla CLI. The binary is proprietary,
    -- so it is downloaded from Ookla's own server at install time and never
    -- bundled with this package.
    if op == "ooklainstall" then
        if is_busy() then
            http.write_json({ status = "err", msg = "busy" })
            return
        end

        local arch = util.trim(sys.exec("uname -m 2>/dev/null") or "")
        local builds = {
            x86_64 = "x86_64", amd64 = "x86_64",
            aarch64 = "aarch64", arm64 = "aarch64",
            armv7l = "armhf", armv7 = "armhf", armv8l = "armhf",
            armv6l = "armel",
            i386 = "i386", i686 = "i386"
        }
        local build = builds[arch]
        if not build then
            http.write_json({ status = "err", msg = "unsupported", arch = arch })
            return
        end

        local url = "https://install.speedtest.net/app/cli/ookla-speedtest-1.2.0-linux-" .. build .. ".tgz"
        local tgz = "/tmp/ookla-cli.tgz"
        local dir = "/tmp/ookla-cli"

        sys.call("rm -rf " .. util.shellquote(dir))
        fs.unlink(tgz)
        sys.call(string.format("mkdir -p %s", util.shellquote(dir)))

        local rc = sys.call(string.format(
            "curl -fSL --connect-timeout 8 --max-time 60 -o %s %s >/dev/null 2>&1",
            util.shellquote(tgz), util.shellquote(url)))
        if rc ~= 0 then
            sys.call("rm -rf " .. util.shellquote(dir))
            fs.unlink(tgz)
            http.write_json({ status = "err", msg = "download" })
            return
        end

        rc = sys.call(string.format("tar -xzf %s -C %s >/dev/null 2>&1",
            util.shellquote(tgz), util.shellquote(dir)))
        fs.unlink(tgz)
        if rc ~= 0 then
            sys.call("rm -rf " .. util.shellquote(dir))
            http.write_json({ status = "err", msg = "extract" })
            return
        end

        local home = "/tmp/ookla-home"
        sys.call("mkdir -p " .. util.shellquote(home))

        local vcmd = string.format("HOME=%s %s/speedtest --version 2>/dev/null",
            util.shellquote(home), util.shellquote(dir))
        local ver = util.trim(sys.exec(vcmd) or "")
        if not ver:match("Speedtest by Ookla") then
            sys.call("rm -rf " .. util.shellquote(dir))
            http.write_json({ status = "err", msg = "incompatible", arch = arch })
            return
        end

        rc = sys.call(string.format(
            "mv %s/speedtest /usr/bin/speedtest && chmod 755 /usr/bin/speedtest",
            util.shellquote(dir)))
        sys.call("rm -rf " .. util.shellquote(dir))

        if rc ~= 0 then
            http.write_json({ status = "err", msg = "install" })
            return
        end

        -- Marker so removal only deletes a binary this package put there.
        fs.writefile("/usr/share/speedlab/.ookla-cli", ver)

        http.write_json({ status = "ok", version = (ver:match("([%d%.]+)")) })
        return
    end

    if op == "uninstall" then
        -- Remove through the same package manager call LuCI's Software page
        -- uses, so the package's own prerm/postrm hooks do the cleaning.
        -- Detached and delayed: removal deletes the files serving this
        -- request, and the reply must be written first.
        if is_busy() then
            http.write_json({ status = "err", msg = "busy" })
            return
        end

        local pm = "if command -v apk >/dev/null 2>&1; then " ..
                   "apk del luci-app-speedlab; else " ..
                   "opkg remove luci-app-speedlab; fi"
        local detach = ""
        if sys.call("command -v setsid >/dev/null 2>&1") == 0 then
            detach = "setsid "
        end
        sys.call(string.format("( %ssh -c %s >/dev/null 2>&1 & ) >/dev/null 2>&1",
            detach, util.shellquote("sleep 2; " .. pm)))

        http.write_json({ status = "ok" })
        return
    end

    if op ~= "run" then
        http.write_json({ status = "err", msg = "Unknown operation." })
        return
    end

    local id = http.formvalue("id") or ""
    if not id:match(SITE_RE) then
        http.write_json({ status = "err", msg = "Invalid test id." })
        return
    end

    if is_busy() then
        http.write_json({ status = "err", msg = "Another test is still running." })
        return
    end

    local ok, msg = start_engine(id)
    if not ok then
        http.write_json({ status = "err", msg = msg })
        return
    end

    http.write_json({ status = "ok", id = id })
end
