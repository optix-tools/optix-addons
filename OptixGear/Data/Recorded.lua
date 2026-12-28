-- Where gear comes from, as recorded in play (vendors, quest rewards, drops with how many
-- were looted): merged from players' OptixGearLog by tools/merge_log.py before each release.
local ADDON, ns = ...
ns.DATA = ns.DATA or {}
ns.DATA.recorded = { vendor = {}, quest = {}, drop = {}, kills = {} }
