export const meta = {
  name: 'come-up-build-full-game',
  description: 'Implement the 50-task full-game plan in parallel worktrees, merging serially into main',
  phases: [
    { title: 'Wave 0', detail: 'frameworks: sim modules, world job registry' },
    { title: 'Wave 1', detail: 'foundations and independent content' },
    { title: 'Wave 2', detail: 'features on wave 1' },
    { title: 'Wave 3', detail: 'polish, endgame, balance' },
    { title: 'Docs', detail: 'TASKS.md and plans' },
  ],
}

const REPO = '/home/prixe/projects/games/come-up'
const tasks = args.tasks.filter(t => t.id !== 'coop-check-fix')
const byId = Object.fromEntries(tasks.map(t => [t.id, t]))
const W0 = ['sim-modules', 'world-job-registry']
const W1 = tasks.filter(t => t.wave === 1 && !W0.includes(t.id)).map(t => t.id)
const W2 = tasks.filter(t => t.wave === 2).map(t => t.id)
const W3 = tasks.filter(t => t.wave === 3 && t.id !== 'docs-tasks').map(t => t.id)

const RULES = `Rules (from Martin, the owner):
- Do NOT write tests and do NOT run Godot, GUT, tools/test.sh or any game binary. Code only. Ignore any test part of the spec.
- Generate as much real, complete, working gameplay code as the spec calls for. No stubs, no TODO placeholders. Wire it in so a player can actually reach and play it (places/marks, keys, prompts, phone, HUD, save/load, host-authoritative ops for co-op like existing features).
- GDScript style as in the repo: typed, tabs, one class_name per file, ## doc comments. Godot 4.7.
- Keep edits to shared hot files (scripts/main.gd, scripts/sim/hustler_sim.gd, hustler_state.gd, hustler_ops.gd, hud.gd, phone.gd) to small hook lines; put the bulk in new files. Read neighbouring code carefully so calls, signal names and function signatures you use really exist.
- Do NOT bump the save version. Store new state through the sim module registry / ext save block (once it exists: see scripts/sim/ for the SimModule registry) with defaults for old saves.
- Do NOT touch addons/engine (subtree owned elsewhere). Only use engine APIs that exist there (read them).
- No names, characters or content copied from existing games.
- Git: you are in your own git worktree. First run: git checkout -B feat/<task-id> main  (the LOCAL main branch: it holds every earlier merged task; check git log shows "Merge feat/sim-modules"; never base on origin/main). When done: git add -- <each path you changed or created> && git commit -m "feat: <short description>" (stage by explicit path: a hook blocks git add -A / git add .; add and commit in one command; conventional message; NO Co-Authored-By or other trailer). Never push. Never touch the main branch or other worktrees.`

const IMPL = {
  type: 'object',
  properties: {
    branch: { type: 'string' },
    committed: { type: 'boolean' },
    summary: { type: 'string', description: 'what was built, keys/places, files' },
    hot_file_edits: { type: 'string', description: 'exactly which hooks were added to shared files' },
  },
  required: ['branch', 'committed', 'summary', 'hot_file_edits'],
}
const MERGE = {
  type: 'object',
  properties: { merged: { type: 'boolean' }, notes: { type: 'string' } },
  required: ['merged', 'notes'],
}

let mergeChain = Promise.resolve()
function serialMerge(fn) {
  const p = mergeChain.then(fn)
  mergeChain = p.catch(() => null)
  return p
}

function implPrompt(id) {
  const t = byId[id]
  return `You implement one task of the Come Up full-game pass. Come Up is a co-op (1-4) crime empire sandbox, Godot 4.7 / GDScript. Read README.md, docs/ARCHITECTURE.md and docs/plans/18-full-game-pass.md (the whole plan, so you know neighbours) first, then the code you hook into.

${RULES}

Task id: ${t.id}
Title: ${t.title}
Spec: read the section "### ${t.id}: ..." in docs/plans/18-full-game-pass.md (the full spec lives there).
Planned new files: ${t.new_files.join(', ') || '(your choice)'}
Planned edits: ${t.touches.join(', ') || '(none)'}
Depends on (already merged into your base, read them and use them): ${t.depends_on.join(', ') || '(none)'}

Return the branch name feat/${t.id}, whether you committed, a summary, and the hot-file hooks you added.`
}

function mergePrompt(id, impl) {
  return `You are the integrator for the Come Up repo at ${REPO} (the main checkout, branch main). Merge branch feat/${id} into main.

Implementer's report: ${JSON.stringify(impl)}

Steps:
1. cd ${REPO}; git status must be clean and on main (if a previous merge was left half-done, git merge --abort first).
2. git merge --no-ff feat/${id} -m "Merge feat/${id}"
3. If conflicts: resolve them so BOTH sides' features survive (typical: hook lines added side by side in scripts/main.gd, hustler_sim.gd, hustler_state.gd, hustler_ops.gd, hud.gd, phone.gd; registry lists; key bindings). Watch for duplicate key bindings, duplicate function names, duplicate class_name, duplicate dictionary keys, and two features claiming the same key: rebind the newer one to a free key and update its prompt text. Then git add -- <resolved paths> && git commit --no-edit (stage by explicit path: a hook blocks git add -A; no trailers).
4. Static check by reading only (do NOT run Godot or tests): grep the repo for leftover conflict markers (<<<<<<<, >>>>>>>), make sure every class_name is unique, and that functions the merged code calls in shared files exist with matching arguments. Fix what you find and commit as "fix: integrate ${id}" (git add -- <paths> && git commit in one command, stage by path, no trailers).
5. If the branch cannot be merged sanely, git merge --abort and report merged=false.
Never push. Never leave staged or uncommitted changes.`
}

async function runWave(name, ids) {
  phase(name)
  log(`${name}: ${ids.length} tasks: ${ids.join(', ')}`)
  const res = await pipeline(ids,
    id => agent(implPrompt(id), { label: `impl:${id}`, phase: name, isolation: 'worktree', schema: IMPL }),
    (impl, id) => impl && impl.committed
      ? serialMerge(() => agent(mergePrompt(id, impl), { label: `merge:${id}`, phase: name, schema: MERGE }))
          .then(m => ({ id, impl, merge: m }))
      : { id, impl, merge: { merged: false, notes: 'not committed' } },
  )
  const ok = res.filter(r => r && r.merge && r.merge.merged).map(r => r.id)
  const bad = ids.filter(i => !ok.includes(i))
  log(`${name}: merged ${ok.length}/${ids.length}${bad.length ? '; not merged: ' + bad.join(', ') : ''}`)
  const sweep = await agent(`You are the integrator for Come Up at ${REPO} (main checkout, branch main). ${name} just merged these features: ${ok.join(', ')}. Do a static integration sweep by READING code only (do NOT run Godot or tests): look for broken cross-feature wiring in scripts/main.gd and scripts/sim/*.gd: calls to functions that don't exist or have wrong arity, duplicate key bindings or prompts, duplicate class_name, duplicate dictionary keys, variables used before declaration, typos in signal names, registries that list a module/job whose file is missing, leftover conflict markers. Fix each issue minimally and commit "fix: ${name.toLowerCase()} integration sweep" (git add -- <paths> && git commit in one command, stage by explicit path since git add -A is blocked, no trailers). Also check that features merged earlier (street-rep, objective-tracker, rival-ai-moves were coded before the SimModule registry existed) store their state through the registry/ext block where cheap. Never push. Report what you fixed.`, { label: `sweep:${name}`, phase: name })
  return { name, ok, bad, results: res, sweep }
}

const DONE = ['sim-modules', 'world-job-registry', 'street-rep', 'objective-tracker', 'rival-ai-moves']
const MERGE_ONLY = ['district-heat', 'player-profiles', 'director-deck']
const out = []
phase('Wave 1')
const moP = Promise.all(MERGE_ONLY.map(id => serialMerge(() => agent(mergePrompt(id, { branch: `feat/${id}`, committed: true, summary: 'finished in an earlier run; read the commit', hot_file_edits: 'see git show' }), { label: `merge:${id}`, phase: 'Wave 1', schema: MERGE })).then(m => ({ id, ok: !!(m && m.merged) }))))
const w1 = await runWave('Wave 1', W1.filter(i => !DONE.includes(i) && !MERGE_ONLY.includes(i)))
const mo = await moP
w1.ok.push(...mo.filter(x => x.ok).map(x => x.id)); w1.bad.push(...mo.filter(x => !x.ok).map(x => x.id))
out.push(w1)
out.push(await runWave('Wave 2', W2))
out.push(await runWave('Wave 3', W3))
phase('Docs')
const allBad = out.flatMap(w => w.bad)
const docs = await agent(`${implPrompt('docs-tasks')}\n\nNote: work directly in the main checkout ${REPO} on branch main instead of a worktree (skip the checkout -b step) and commit there as "docs: full-game pass in TASKS.md and plans". Tasks that did NOT merge: ${allBad.join(', ') || 'none'}; mark those as not done. Read git log to see what landed.`, { label: 'docs-tasks', phase: 'Docs' })
return { waves: out.map(w => ({ name: w.name, ok: w.ok, bad: w.bad, sweep: w.sweep, summaries: w.results.filter(Boolean).map(r => ({ id: r.id, summary: r.impl && r.impl.summary, merge: r.merge && r.merge.notes })) })), docs }
