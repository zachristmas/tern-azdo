--!strict
-- azdo, window half: palette commands that open the tern-azdo binary in a
-- new tab or beside the focused pane.

local GROUP = "Azure DevOps"

local function launch(cx: WindowCx, how: "tab" | "split")
	if how == "split" then
		local pane = cx.session:focused()
		if pane then
			cx.layout:split(pane, "right", { command = "tern-azdo" })
			return
		end
	end
	cx.layout:new_tab({ command = "tern-azdo" })
end

tern.command({
	id = "open",
	title = "Azure DevOps: Pull Requests",
	icon = "git-pull-request",
	group = GROUP,
	run = function(cx)
		launch(cx, "tab")
	end,
})

tern.command({
	id = "open_split",
	title = "Azure DevOps: Pull Requests Beside Current Pane",
	icon = "git-pull-request",
	group = GROUP,
	run = function(cx)
		launch(cx, "split")
	end,
})

-- Update: runs update.ps1 from the repo this plugin is linked from (pull, build, swap the
-- binary, reload). Needs a linked checkout: an installed copy has no update.ps1 beside it.
tern.command({
	id = "update",
	title = "Azure DevOps: Update",
	icon = "refresh",
	group = GROUP,
	run = function(cx)
		local script = tern.plugin.dir .. "/../update.ps1"
		if not tern.fs.exists(script) then
			cx:toast("error", "Azure DevOps", "update.ps1 not found beside the plugin; link the tern-azdo checkout")
			return
		end
		cx:toast("info", "Azure DevOps", "Updating (pull, build, install)...")
		tern.process.run({ "pwsh", "-NoProfile", "-File", script }, { timeout_ms = 600000 }, function(result, cx2)
			if not cx2 then
				return
			end
			if result.status == 0 then
				local last = string.match(result.stdout, "([^\r\n]+)%s*$") or "done"
				cx2:toast("success", "Azure DevOps", last .. ". Reopen the pane to use it.")
			else
				local err = string.match(result.stderr, "([^\r\n]+)%s*$") or ("exit " .. result.status)
				cx2:toast("error", "Azure DevOps update failed", err)
			end
		end)
	end,
})
