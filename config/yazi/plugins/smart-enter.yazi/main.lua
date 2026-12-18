--- @sync entry
-- smart-enter.yazi — Enter: directory -> enter it; file -> open with the default opener (xdg-open)
return {
	entry = function()
		local h = cx.active.current.hovered
		ya.emit(h and h.cha.is_dir and "enter" or "open", { hovered = true })
	end,
}
