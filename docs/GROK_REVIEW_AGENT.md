# Grok QA reviewer (opt-in)

This is an advisory review agent for ASCEND. It is deliberately separate from the game and does not build, run or merge game code.

## Activation — owner only
1. Review and merge feature/grok-review-agent into main when satisfied. Do not merge other work just to activate it.
2. In your own Grok API console (https://console.x.ai/), check available API credits, set a small spending cap if supported, and create an API key. The Grok web subscription alone may not provide API credits. Never paste the key into chat, docs, terminal history, or a commit.
3. In repository Settings → Secrets and variables → Actions, create the repository secret XAI_API_KEY. Under Variables create GROK_MODEL with a model ID available to your API account (for example grok-4.7 if listed).
4. Run Actions → Grok QA Reviewer → Run workflow on main and enter an open same-repository PR number. Start with ONE manual review. Read the comment and workflow log; verify the model and billing actually work.
5. For automatic review, create the repository variable GROK_AUTO_REVIEW with value true, then create/apply the grok-review label to selected PRs. Open, reopen, new commits, ready-for-review and label events can trigger reviews. Remove the label or set the variable to false to disable automatic reviews. Manual runs still require the key.
6. Keep your own provider budget small and check usage. Each run makes at most one bounded model request, but repeated PR updates can create many runs. Concurrency cancels superseded jobs but cannot guarantee zero billing. Disable the Actions workflow itself to stop both manual and automatic reviews.

## Scope and trust
The workflow executes trusted main-branch logic only; it never checks out or executes PR code. It reads selected textual diff paths and authoritative base docs through GitHub API, sends that limited content to Grok's Responses API, and posts one advisory PR comment. It requests no tools from the model, and the GitHub token is limited to repository reading and PR comments. It does not approve, merge, modify code, change tasks, send credentials or grant agent permissions. It does send private project content to the Grok API, so enable it only if you are comfortable with that provider's processing and retention policies. It requests store=false, which is not a promise of zero retention. Redaction is best effort: never commit secrets.

Reviews are bounded to the first 100 files and 35,000 patch characters. Base-document context is capped at 20,000 characters. The Grok API call requests low reasoning effort and has a 240-second timeout; the job times out after eight minutes. There are no automatic retries for failed API calls. A timeout can still incur API usage. Context is limited; missing binary/large/excluded files, security-sensitive workflow changes and cross-file behavior require manual review. Review comments are advisory and can contain errors or maliciously influenced suggestions; never execute them blindly. Passing workflow status means the comment ran, not the PR is correct.

## Agent handoff
- Every developer owns a feature branch and opens a PR with task ID, changes, test evidence, and known limitations.
- Grok responds with a verdict, prioritized findings, fixes, required tests and suggested next eligible task.
- Developers read the comment, fix their branch, and push for re-review.
- A human approves the merge and checks dependencies in TASKS.md. Grok cannot launch Claude, Codex or Copilot sessions; fully autonomous assignment requires a separate integrations/orchestration layer. Do not claim Roblox Studio tests ran.
- Keep original main branch review rules unchanged.

## Verification
Python syntax and YAML parsing checked locally. Mocked review, missing key, draft and fork-skip logic checked. Actual GitHub workflow, API auth, billing and model output remain untested until the owner enables them. The Grok reviewer is not a substitute for CI tests or Studio playtesting.
