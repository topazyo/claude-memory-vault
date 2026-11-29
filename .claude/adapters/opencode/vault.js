// .claude/adapters/opencode/vault.js
// OpenCode adapter for this vault. Setup and verification: docs/harnesses/opencode.md.
//
// One file for both OpenCode plugin APIs. The default export is one object:
//   - server(): the V1 plugin API (the `opencode-ai` CLI, 1.18.29 or newer, from
//     which OpenCode's documentation supports this object form);
//   - setup(): the V2 plugin API (the `@opencode/cli` CLI, 2.x).
// OpenCode documents that V1 calls server(), and that V2 calls setup() and
// ignores server(). Neither CLI has been run against this file: the test suite
// drives both halves with stand-ins (docs/harnesses/opencode.md).
// It imports only node:child_process and node:path, both built in.
//
// OPT-IN. OpenCode runs every file in .opencode/plugins/ at startup without
// asking, so this plugin ships outside that folder. Copy it to
// .opencode/plugins/vault.js once you have read it.
//
//   - Denies reads of .env, .env.* and anything under secrets/, the same set
//     .claude/rules/security.md names. (OpenCode's V1 CLI already denies *.env
//     reads by default; the V2 CLI only asks first.)
//   - Runs .claude/hooks/vault-lint.sh on every file the agent writes.
//   - Records each compaction with .claude/hooks/postcompact-wrap-up.sh: on V1
//     the session.compacted event, on V2 session.compaction.ended, a name only
//     V2's SDK types give.
//
// Both scripts are advisory: their failures never fail the tool call.

import { spawn } from "node:child_process"
import path from "node:path"

const EDIT_TOOLS = new Set(["write", "edit", "apply_patch"])
// V2's permissions page names its edit tools `edit`, `write` and `patch`;
// `apply_patch` stays in case a V2 build keeps V1's name.
const V2_EDIT_TOOLS = new Set(["write", "edit", "patch", "apply_patch"])
const DENIED = "vault: reading .env, .env.* and secrets/ is denied by .claude/rules/security.md"
const COMPACTED = "session.compaction.ended"

// Case-insensitive: Windows and macOS file systems ignore case, so ".ENV" and
// "Secrets/" open the same files as ".env" and "secrets/". Windows also opens
// ".env ", ".env." and ".env::$DATA" as ".env", and "secrets./x" as secrets/x,
// so each part loses an NTFS stream suffix and its trailing dots and spaces
// before it is compared, as the Pi and omp guards do (1.7.1).
// A drive-relative first part, C:.env, names .env in that drive's current
// folder, so its drive is taken off first; and ENV~1, or ENV~1.LOC, is the 8.3
// short name Windows gives .env or .env.local, which opens the same file. Once
// more than four names in a folder share that stem, Windows names the rest with
// two letters and four hex digits, EN1A2B~1.
function isSecret(file) {
  const parts = String(file ?? "")
    .split(/[\\/]/)
    .map((part, i) => (i === 0 && /^[a-z]:./i.test(part) ? part.slice(2) : part))
    .map((part) => part.replace(/:.*$/s, "").replace(/[. ]+$/, "").toLowerCase())
  const base = parts[parts.length - 1]
  return base === ".env" || base.startsWith(".env.") || /^env~[0-9]/.test(base) || /^en[0-9a-f]{4}~[0-9]/.test(base) || parts.includes("secrets")
}

// A patch names each file it writes in an "*** Add File:", "*** Update File:"
// or "*** Move to:" header.
function patchedFiles(text) {
  if (typeof text !== "string") return []
  const files = []
  for (const line of text.split(/\r?\n/)) {
    const match = /^\*\*\* (?:Add File|Update File|Move to): (.+)$/.exec(line)
    if (match) files.push(match[1].trim())
  }
  return files
}

function editedFiles(args) {
  return [args?.filePath, ...patchedFiles(args?.patchText)].filter(Boolean)
}

// V2: the same folder however it is spelled (separators, a trailing one, and
// letter case where the file system ignores it). It compares spellings, not
// identity: an 8.3 short name or a path through a link still differs.
function samePath(a, b) {
  const norm = (p) => {
    const r = path.resolve(String(p))
    return process.platform === "win32" || process.platform === "darwin" ? r.toLowerCase() : r
  }
  return norm(a) === norm(b)
}

// V2 has no $ shell helper, so a hook script runs through spawn. This never
// rejects and never throws: a missing bash, a script that exits before reading
// its input, or a closed pipe all end in a resolved { code }.
function run(root, script, args, stdinText) {
  return new Promise((resolve) => {
    let child
    try {
      child = spawn("bash", [`${root}/.claude/hooks/${script}`, ...args], {
        cwd: root,
        stdio: [stdinText === undefined ? "ignore" : "pipe", "ignore", "ignore"],
        windowsHide: true,
      })
    } catch {
      resolve({ code: -1 })
      return
    }
    child.on("error", () => resolve({ code: -1 }))
    child.on("close", (code) => resolve({ code }))
    if (stdinText !== undefined && child.stdin) {
      child.stdin.on("error", () => {})
      child.stdin.end(stdinText)
    }
  })
}

export default {
  id: "claude-memory-vault",

  // V1 plugin API: OpenCode calls server() with { $, worktree, directory, ... }
  // and uses the hooks it returns.
  async server({ $, worktree, directory }) {
    const root = worktree || directory
    const hooks = `${root}/.claude/hooks`
    // Arguments are recorded before the tool runs and read back afterwards, keyed
    // by call id, so the after-hook does not depend on where OpenCode puts them.
    const pending = new Map()

    return {
      "tool.execute.before": async (input, output) => {
        const args = output?.args ?? {}
        if (input.tool === "read" && isSecret(args.filePath)) {
          throw new Error(DENIED)
        }
        if (EDIT_TOOLS.has(input.tool)) pending.set(input.callID, args)
      },

      "tool.execute.after": async (input) => {
        if (!EDIT_TOOLS.has(input.tool)) return
        const args = pending.get(input.callID) ?? {}
        pending.delete(input.callID)
        const files = editedFiles(args)
        if (files.length === 0) return
        await $`bash ${hooks}/vault-lint.sh -- ${files}`.cwd(root).quiet().nothrow()
      },

      event: async ({ event }) => {
        if (event?.type !== "session.compacted") return
        const payload = JSON.stringify({ session_id: event.properties?.sessionID ?? "", trigger: "auto" })
        await $`bash ${hooks}/postcompact-wrap-up.sh < ${new Response(payload)}`.cwd(root).quiet().nothrow()
      },
    }
  },

  // V2 plugin API: OpenCode calls setup(ctx); hooks are registered on ctx, and
  // the function returned is called when the plugin unloads.
  async setup(ctx) {
    const here = ctx.location.directory
    const root = ctx.location.project?.directory || here

    await ctx.tool.hook("execute.before", (event) => {
      if (event.tool === "read" && isSecret(event.input?.filePath)) throw new Error(DENIED)
    })

    // execute.after carries the call's input. It runs on success and on error:
    // a failed apply_patch can leave files half written, and the lint is advisory.
    await ctx.tool.hook("execute.after", async (event) => {
      if (!V2_EDIT_TOOLS.has(event.tool)) return
      const files = editedFiles(event.input)
      if (files.length === 0) return
      await run(root, "vault-lint.sh", ["--", ...files])
    })

    // The event stream is the server's, not this vault's: a compaction whose
    // location is another folder is not recorded here. One bad event is
    // skipped, never the end of the subscription.
    const controller = new AbortController()
    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({ types: [COMPACTED], signal: controller.signal })) {
          try {
            if (event?.type !== COMPACTED) continue
            const where = event.location?.directory
            if (where !== undefined && !samePath(where, here)) continue
            const data = event.data
            const payload = JSON.stringify({
              session_id: data?.sessionID ?? "",
              trigger: data?.reason === "manual" ? "manual" : "auto",
            })
            await run(root, "postcompact-wrap-up.sh", [], payload)
          } catch {
            // advisory: this event is not recorded
          }
        }
      } catch {
        // the subscription ended or was aborted
      }
    })()
    return () => controller.abort()
  },
}
