local ADDON, GN = ...

-- Tells Locale.lua, which loads next, where its functions go and where the language choice is saved.
GN.LocaleHost = GN
GN.LocaleStore = {
  get = function() return type(GrandNotifierDB) == "table" and GrandNotifierDB.language or nil end,
  set = function(code)
    if type(GrandNotifierDB) == "table" then GrandNotifierDB.language = code end
  end,
}
