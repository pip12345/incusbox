---
id: ibx-1uhc
status: closed
deps: [ibx-fmco]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 2
assignee: pip
---
# Migrate the current agent container into ibx

One-off script, not an ibx feature. Copy persisted dirs from the old container's /root into the shared state dir, rewrite /root paths to the user's home where state is keyed by path (~/.claude.json projects, ~/.claude/projects/-root, opencode db, pi sessions). Do after ibx works and while the old session is not running. Then move the ibx repo to the host and mount it.


## Notes

**2026-12-06T00:38:23Z**

Scripts in the old container at /var/tmp/ibx-migrate: pack.sh (run there as root) makes state.tar (persisted dirs relative to home, no agent binaries, opencode.db via SQLite backup API) and work.tar (ibx repo, incus-break, notes). migrate.py (run on host) backs up the state dir, unpacks, rewrites /root -> $HOME: claude .claude.json projects + plugin json, claude projects/-root folder + cwd in transcripts, pi sessions/--root-- folder + cwd, opencode project.worktree/session_v2.directory/tui tabs/frecency.
Finding: opencode project id for non-git dirs is sha1('directory:' + path), so moving a project changes its id. migrate.py recomputes it and updates every project_id column and the shell/<id> folder. Without this opencode creates a new empty project and old sessions vanish.
Finding: pi's claude-agent provider needs the claude executable (PATH or PI_CLAUDE_PATH) and CLAUDE_CONFIG_DIR.
Dry run as a uid-1001 user with home /home/tester: opencode session list shows all 11 sessions, claude -p --resume works, pi -c recalls the migrated session.

**2026-12-06T00:57:53Z**

Done. The agent now runs in box mainbox (project ibx) as pip. Verified inside: all persisted dirs mounted, opencode/claude/pi on PATH, sudo, incus access to the old clanker project, ~/code mounted with the ibx repo.
