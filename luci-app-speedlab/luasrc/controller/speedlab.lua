-- SPDX-License-Identifier: MIT
-- SpeedLab - LuCI controller.
--
-- Engines are fetched on demand into /tmp (tmpfs) and verified with
-- SHA-256 before they run, so a router that never runs a test never stores
-- that test's code.

module("luci.controller.speedlab", package.seeall)

local fs      = require "nixio.fs"
local sys     = require "luci.sys"
local util    = require "luci.util"
local jsonc   = require "luci.jsonc"
local http    = require "luci.http"
local dispatcher = require "luci.dispatcher"

local CORE      = "/usr/bin/speedlab"
local RUN_DIR   = "/tmp/speedlab"
local ENG_DIR   = RUN_DIR .. "/engines"
local OUT_DIR   = RUN_DIR .. "/out"
local BUSY      = RUN_DIR .. "/busy"
local CURRENT   = RUN_DIR .. "/current"
local CATALOG   = "/usr/share/speedlab/catalog.json"
local EXTRA_DIR = "/etc/speedlab/engines.d"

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
        return { status = "running", id = id }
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

local function fetch_engine(e, base)
    if fs.access(ENG_DIR .. "/" .. e.id .. ".sh") then return true end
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
