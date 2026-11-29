# Shipwright

**Evidence-driven releases for AI coding agents.**

A release skill you invoke by hand. It reads how your repository already ships — base
branch, tag format, changelog shape, entry marker, language, whether there is a release
pull request at all — then writes the changelog section from analysed code history, opens
or updates the release pull request, and cuts the tag and GitHub Release after you merge.

It does not ask your project to adopt a format. It reads the one you already have.

<p align="center">
  <a href="#english">English</a> · <a href="#繁體中文">繁體中文</a>
</p>

---

## English

### What it does

- **Learns your conventions from your own history.** Base branch, tag format, changelog
  path and heading shape, entry marker, grouping, ordering, language, pull request and
  release note shapes — read from what the repository already did, shown with the evidence
  behind each one, and cached only after you confirm.
- **Writes entries from analysed code, not commit subjects.** A subject can be wrong, can
  describe intent rather than outcome, and routinely omits the part a user cares about. A
  changelog written from subjects looks exactly as good as one written from diffs, which is
  why the substitution is refused rather than judged case by case.
- **Never overwrites what you wrote.** An existing version section is your work: entries
  are added around it, wording is kept verbatim, near-duplicates resolve in favour of the
  human line.
- **Previews every mutation.** The exact diff, the exact pull request body, the exact
  release notes — shown and confirmed before anything is written, pushed or created.
- **Resumes.** Every run re-detects where the release stands. Run it again after the merge
  and it cuts the tag; run it twice and nothing happens twice.
- **Never merges your pull request.** It reports the URL and stops.

### Requirements

- **Git** and the **GitHub CLI** (`gh`), authenticated — check with `gh auth status`.
- An AI coding agent that supports skills and can run shell commands.
- Optional: [git-worklog](https://github.com/g761007/git-worklog), which persists per-day
  code analysis that Shipwright reads instead of re-analysing diffs each release.

GitHub only. The workflow depends on `gh pr` and `gh release`; GitLab, Bitbucket and others
are not supported. Agent-neutral is not provider-neutral.

### Installation

#### Using the skills CLI (recommended)

The [skills CLI](https://github.com/vercel-labs/skills) installs into Claude Code and 75+
other agents with one command:

```bash
# Install to the current project
npx skills add g761007/shipwright-skill

# Install globally, targeting Claude Code
npx skills add g761007/shipwright-skill -g -a claude-code

# List what's in the repo without installing
npx skills add g761007/shipwright-skill --list
```

It installs the skill under the name `shipwright`, so the command is `/shipwright`.

Reaching 75+ agents is the CLI's capability, not a claim about this skill — the hosts
Shipwright has actually been tested on are in [Support](#support).

#### By hand

This directory *is* the skill. Install it by placing `shipwright/` where your host discovers
skills:

```bash
git clone https://github.com/g761007/shipwright-skill.git

# user-level
cp -R shipwright-skill/shipwright ~/.claude/skills/shipwright

# or project-level, inside a target repo
cp -R shipwright-skill/shipwright <your-project>/.claude/skills/shipwright
```

Prefer a symlink while developing, so edits take effect immediately:

```bash
ln -s "$(pwd)/shipwright" ~/.claude/skills/shipwright
```

Each release also attaches a `skill.zip` containing just the skill, if you would rather not
clone the repository.

**The directory name is the command name.** Install it as `shipwright/` and the command
is `/shipwright`. Rename the directory and you rename the command — the `name` in the
frontmatter is only the label shown in skill listings.

#### Upgrading from 1.x

Through 1.x the directory was `ship/` and the command `/ship`. Claude Code has since added a
built-in `/ship`, so 2.0.0 renames both to `shipwright`. Installing 2.0.0 does not remove the
1.x copy — delete the old `ship` directory wherever you put it: for a skills CLI install,
`.agents/skills/ship` and the `.claude/skills/ship` symlink pointing at it; for a manual one,
`~/.claude/skills/ship` or `<your-project>/.claude/skills/ship`. Left in place, two commands
answer to `/ship`.

If you pasted the [release rule](#you-have-to-type-shipwright) into a `CLAUDE.md` or
`AGENTS.md`, change `ship` and `/ship` there to `shipwright` and `/shipwright`. The
convention cache, `.shipwright/conventions.json`, is unchanged and needs nothing.

### You have to type `/shipwright`

The skill carries `disable-model-invocation: true`. On Claude Code that removes it from the
model's skill listing entirely, so it cannot start on its own. Describing a release will not
reach it. Typing the command will:

```
/shipwright                      inspect the current release state and stop
/shipwright 4.4.1                release 4.4.1
/shipwright 4.4.1 2026-08-01     …with the release date supplied up front
/shipwright continue last time   natural language works, after the command
```

**Know the failure mode this accepts.** Ask for a release *without* the slash and nothing
will announce that this skill exists. Your agent will simply proceed: changelog entries
paraphrased from commit subjects, a pull request opened, possibly a tag and a GitHub Release
created — with no convention detection, no release date from you, no previews, and no rule
against merging. That output looks like a release and is exactly the commit-message
paraphrase this tool exists to refuse.

It is a deliberate trade: explicit control over when a release begins, at the cost of a
silent fallback when the command is forgotten. Unlike a tool that only writes local files,
**this fallback reaches your remote repository.**

There is one mitigation, and you install it yourself. Paste this into your project's
`CLAUDE.md` or `AGENTS.md`:

```markdown
## Releases

Release work goes through the `shipwright` skill. Do not write a CHANGELOG section, open a
release pull request, create a tag, or create a GitHub Release directly — run `/shipwright`
and let it drive. If `/shipwright` is unavailable, say so and stop.
```

### The workflow

```
/shipwright
  │
  ▼
Load or learn this repository's conventions        ← evidence shown, you confirm
  │
  ▼
Detect the release state, report it, stop          ← read-only; you choose to continue
  │
  ├─ changelog incomplete
  │     └─ analyse code history → write section → preview → commit → push
  │
  ├─ changelog done, this project uses release PRs
  │     └─ open the PR, or update the one that exists → report URL → stop
  │        (you merge; run /shipwright again afterwards)
  │
  ├─ changelog done, this project does not use release PRs
  │     └─ create the tag and GitHub Release from the changelog commit
  │
  ├─ release PR merged
  │     └─ create the tag and GitHub Release from the merge commit
  │
  └─ tag and release already exist
        └─ report and stop
```

### What it remembers

One file per repository:

```
.shipwright/conventions.json
```

It holds the detection *result* — not a template. Copying it between repositories imposes
the wrong project's conventions silently, so a first run in a new repository is supposed to
be a cache miss. After the first write you decide whether to commit it (the team shares one
convention) or gitignore it (personal). Shipwright will not decide that for you, and will
not commit it on its own.

Nothing else is stored. There is no user-level state directory and no environment variable —
anything machine-specific, such as where git-worklog is installed, is resolved fresh each
run so that a committed cache never carries one developer's filesystem into everyone else's
checkout.

### Two release flows, and why you are asked

Some projects release through a version branch and a release pull request. Others commit the
changelog straight onto the default branch and tag it. Shipwright supports both, and **asks
which one applies** rather than inferring it.

The reason is that absence of evidence is not evidence here. A repository with no release
pull request in its history might not use them — or might simply not have released yet.
Guessing the first would mean never helping anyone open their first release PR. So the
answer is recorded from you, in the cache's `pr` field: a shape if you use pull requests, an
explicit `null` if you do not.

### git-worklog (optional)

If your repository has a `.git-worklog/` directory, Shipwright reads that persisted analysis
instead of re-reading diffs. It locates the tool by contract — the `git-worklog` command on
`PATH`, or the module form inside the skill directory — and asks once if it cannot find it.
Without it, Shipwright reads the diffs directly and says so in its report.

When the worklog has gaps, Shipwright stops and asks **you** to fill them with
`/git-worklog <date>`. It cannot do that for you: git-worklog is user-invoked too, which
means the two skills are invisible to each other and only you can hand off between them.
Decline, and it falls back to reading those days' diffs directly and discloses the mixed
provenance.

### Design principles

1. **Learn, don't assume** — anything the repository's history can establish is detected,
   not guessed. What it cannot establish is asked about.
2. **Evidence before automation** — entries describe what the code did. Commit subjects
   index the work; they do not describe it.
3. **The repository is the source of truth** — the skill adapts to the project, never the
   other way round.
4. **You stay in control** — the release date, every convention, every diff, every push,
   every remote object. Merging is always yours.
5. **Preview every mutation** — prepare, preview, confirm, execute, report.
6. **Every stage is resumable** — no run assumes it is the first.
7. **The user invokes the skill** — it never starts itself.

### Support

| Host | Status |
| --- | --- |
| Claude Code | Supported |
| Codex, Gemini CLI (via `shipwright/agents/openai.yaml`) | Manifest shipped, **not yet tested** |
| Everything else | Unsupported |

| Provider | Status |
| --- | --- |
| GitHub | Supported |
| GitLab, Bitbucket, Azure DevOps, Gitea | Unsupported |

The manifest for non-Claude hosts lives inside the skill directory, so copying `shipwright/` is
the whole installation. This README will not claim a host works before it has been tested on
one.

### Not in scope

Choosing the version number. Editing version or build numbers in project configuration.
Merging the pull request. Deploying. App store submission. Working around branch protection.
Guessing release notes from commit subjects. Monorepos and multi-package releases. Making
your repository adopt a format it does not use.

### Roadmap

- **v1.0** — this release: user-invoked, agent-neutral, both release flows, test harness.
- **v1.1** — Codex and Gemini CLI verified on real repositories; more test cases; installation
  via [skillpod](https://github.com/g761007/skillpod-cli).
- **v2.0** — provider abstraction, if there is demand for GitLab or Bitbucket.

Nothing beyond v1.0 is promised.

### Contributing

Issues and pull requests are welcome. Two rules that are not up for negotiation: the
confirmation gates stay, and commit subjects never become a content source.

### License

MIT — see [LICENSE](LICENSE).

---

## 繁體中文

**為 AI Coding Agent 打造、以證據為基礎的發版流程。**

Shipwright 是一個由你手動呼叫的發版 skill。它會讀取你的 repository 既有的發版方式 ——
base branch、tag 格式、CHANGELOG 形狀、條目標記、語言、甚至是否有 release pull request ——
然後從**實際分析過的程式碼歷史**撰寫 CHANGELOG 區段、建立或更新 release pull request，
並在你 merge 之後建立 tag 與 GitHub Release。

它不會要求你的專案改用某種格式，而是讀取你已經在用的那一種。

### 它做什麼

- **從你自己的歷史學習慣例。** base branch、tag 格式、CHANGELOG 路徑與標題形狀、條目標記、
  分組、排序、語言、PR 與 release notes 的形狀 —— 全部從 repository 實際做過的事讀出來，
  連同每一項的證據一起顯示，經你確認後才寫入快取。
- **條目來自分析過的程式碼，不是 commit subject。** subject 可能寫錯、可能描述意圖而非結果，
  而且經常漏掉使用者真正在意的部分。用 subject 拼出來的 CHANGELOG 看起來與用 diff 寫的一樣好，
  這正是為什麼這種替換必須直接拒絕，而不是逐案判斷。
- **絕不覆蓋你寫的內容。** 既有的版本區段是你的作品：新條目加在它周圍，原有文字逐字保留，
  語意近似的重複一律保留人工那一行。
- **每一次變更都先預覽。** 完整的 diff、完整的 PR body、完整的 release notes ——
  在任何寫入、push 或建立動作之前顯示並取得確認。
- **可以中斷後繼續。** 每次執行都重新判斷發版進行到哪裡。merge 之後再跑一次就建立 tag；
  跑兩次不會做兩次。
- **絕不幫你 merge pull request。** 它回報 URL 然後停下。

### 系統需求

- **Git** 與已登入的 **GitHub CLI**（`gh`）—— 用 `gh auth status` 確認。
- 一個支援 skill 且能執行 shell 指令的 AI coding agent。
- 選用：[git-worklog](https://github.com/g761007/git-worklog)。它會把每日的程式碼分析
  沉澱下來，讓 Shipwright 直接讀取，而不必每次發版重新分析 diff。

**僅支援 GitHub。** 流程依賴 `gh pr` 與 `gh release`；GitLab、Bitbucket 等皆不支援。
Agent-neutral 不等於 provider-neutral。

### 安裝

#### 使用 skills CLI（建議）

[skills CLI](https://github.com/vercel-labs/skills) 一行指令即可安裝到 Claude Code
以及其他 75+ 種 agent：

```bash
# 安裝到目前的專案
npx skills add g761007/shipwright-skill

# 全域安裝，指定 Claude Code
npx skills add g761007/shipwright-skill -g -a claude-code

# 只列出這個 repo 內有哪些 skill，不安裝
npx skills add g761007/shipwright-skill --list
```

它會以 `shipwright` 這個名稱安裝，因此指令仍是 `/shipwright`。

能裝進 75+ 種 agent 是這個 CLI 的能力，不是對本 skill 的支援宣稱 ——
Shipwright 實際測過的 host 請見[支援範圍](#支援範圍)。

#### 手動安裝

`shipwright/` 這個目錄本身就是 skill，把它放到你的 host 會尋找 skill 的位置即完成安裝：

```bash
git clone https://github.com/g761007/shipwright-skill.git

# 使用者層級
cp -R shipwright-skill/shipwright ~/.claude/skills/shipwright

# 或專案層級，放在目標 repo 內
cp -R shipwright-skill/shipwright <your-project>/.claude/skills/shipwright
```

開發時建議用 symlink，修改立即生效：

```bash
ln -s "$(pwd)/shipwright" ~/.claude/skills/shipwright
```

每個 release 也會附上只含 skill 的 `skill.zip`，不想 clone 整個 repository 可以直接下載。

**目錄名就是指令名。** 裝成 `shipwright/`，指令就是 `/shipwright`。改了目錄名就改了指令名 ——
frontmatter 裡的 `name` 只是 skill 清單顯示的標籤。

#### 從 1.x 升級

1.x 的目錄是 `ship/`、指令是 `/ship`。Claude Code 後來內建了自己的 `/ship`，所以 2.0.0 把兩者
都改名為 `shipwright`。安裝 2.0.0 不會移除 1.x 那一份，請自己刪掉舊的 `ship` 目錄：用 skills CLI
安裝的是 `.agents/skills/ship` 以及指向它的 `.claude/skills/ship` symlink；手動安裝的是
`~/.claude/skills/ship` 或 `<your-project>/.claude/skills/ship`。不刪的話，就會有兩個指令同時
對應 `/ship`。

如果你曾把[發版守則](#你必須自己輸入-shipwright)貼進 `CLAUDE.md` 或 `AGENTS.md`，請把裡面的
`ship` 與 `/ship` 改成 `shipwright` 與 `/shipwright`。慣例快取 `.shipwright/conventions.json`
沒有變動，不需要處理。

### 你必須自己輸入 `/shipwright`

這個 skill 帶有 `disable-model-invocation: true`。在 Claude Code 上，這會讓它**完全**從
模型的 skill 清單中消失，因此無法自行啟動。單純描述發版不會叫到它，輸入指令才會：

```
/shipwright                      檢視目前發版狀態然後停下
/shipwright 4.4.1                發佈 4.4.1
/shipwright 4.4.1 2026-08-01     連發版日期一起給
/shipwright 繼續上次的            指令之後可以接自然語言
```

**請理解這個設計接受了什麼失敗模式。** 如果你**沒有**輸入斜線就要求發版，不會有任何東西
告訴你這個 skill 存在。你的 agent 會直接動手：從 commit subject 改寫出 CHANGELOG 條目、
開 pull request、甚至建立 tag 與 GitHub Release —— 沒有慣例偵測、沒有向你索取發版日期、
沒有預覽、也沒有「不得 merge」的規則。那份產出看起來像發版成果，而它正是這個工具存在的理由
所要拒絕的那種 commit message 改寫。

這是刻意的取捨：換得對「發版何時開始」的明確控制權，代價是忘記輸入指令時會有一條無聲的
退路。而且與只寫本地檔案的工具不同，**這條退路會動到你的遠端 repository。**

緩解方式只有一個，而且要你自己裝上。把下面這段貼進你專案的 `CLAUDE.md` 或 `AGENTS.md`：

```markdown
## Releases

Release work goes through the `shipwright` skill. Do not write a CHANGELOG section, open a
release pull request, create a tag, or create a GitHub Release directly — run `/shipwright`
and let it drive. If `/shipwright` is unavailable, say so and stop.
```

### 流程

```
/shipwright
  │
  ▼
載入或學習這個 repository 的慣例                    ← 顯示證據，由你確認
  │
  ▼
偵測發版狀態、回報、停下                            ← 全唯讀；由你決定是否繼續
  │
  ├─ CHANGELOG 未完成
  │     └─ 分析程式碼歷史 → 寫入區段 → 預覽 → commit → push
  │
  ├─ CHANGELOG 完成，此專案使用 release PR
  │     └─ 建立 PR，或更新既有的那一個 → 回報 URL → 停下
  │        （由你 merge；merge 後再跑一次 /shipwright）
  │
  ├─ CHANGELOG 完成，此專案不使用 release PR
  │     └─ 以 CHANGELOG commit 為 target 建立 tag 與 GitHub Release
  │
  ├─ release PR 已 merge
  │     └─ 以 merge commit 為 target 建立 tag 與 GitHub Release
  │
  └─ tag 與 release 都已存在
        └─ 回報後停下
```

### 它記住什麼

每個 repository 一個檔案：

```
.shipwright/conventions.json
```

它存放的是偵測**結果**，不是設定模板。在 repository 之間複製它，等於無聲地把另一個專案的
慣例套上來，所以在新 repository 的第一次執行**本來就應該**是 cache miss。第一次寫入後，
由你決定要 commit（團隊共用同一套慣例）或 gitignore（僅個人使用）。Shipwright 不會替你決定，
也不會自行 commit 它。

除此之外什麼都不存。沒有使用者層級的狀態目錄、沒有環境變數 —— 任何與機器相關的資訊
（例如 git-worklog 裝在哪裡）都是每次執行現場解析，這樣一份被 commit 的快取才不會把某個
開發者的檔案系統結構帶進所有人的 checkout。

### 兩種發版流程，以及為什麼要問你

有些專案透過 version branch 加 release pull request 發版；有些直接把 CHANGELOG commit
在預設分支上然後打 tag。Shipwright 兩種都支援，而且是**問你哪一種**，不是推論。

理由是：在這件事上，沒有證據不等於證據。一個歷史中沒有 release pull request 的 repository，
可能是不用 PR，也可能只是還沒發過版。若擅自認定是前者，就永遠不會幫任何人開出他的第一個
release PR。所以答案由你提供，記錄在快取的 `pr` 欄位：用 PR 就是一個形狀定義，不用就是明確的
`null`。

### git-worklog（選用）

如果你的 repository 有 `.git-worklog/` 目錄，Shipwright 會讀取那份已沉澱的分析，而不是重新
讀 diff。它以契約定位這個工具 —— `PATH` 上的 `git-worklog` 指令，或 skill 目錄內的模組形式 ——
找不到時會問你一次。沒有這個工具時，Shipwright 會直接讀 diff，並在報告中說明。

當 worklog 有缺口時，Shipwright 會停下來請**你**用 `/git-worklog <日期>` 補齊。它不能代勞：
git-worklog 同樣是 user-invoked，這代表兩個 skill 對彼此是隱形的，只有你能在它們之間接力。
若你選擇不補，它會退回直接讀那幾天的 diff，並在報告中揭露來源不一致。

### 設計理念

1. **Learn, don't assume** —— 凡是 repository 歷史能確立的都用偵測，不用猜；確立不了的就問。
2. **Evidence before automation** —— 條目描述程式碼實際做了什麼。commit subject 是工作的索引，
   不是工作的描述。
3. **Repository is the source of truth** —— skill 適應專案，不是反過來。
4. **你保有控制權** —— 發版日期、每一項慣例、每一份 diff、每一次 push、每一個遠端物件。
   merge 永遠是你的事。
5. **Preview every mutation** —— 準備、預覽、確認、執行、回報。
6. **Every stage is resumable** —— 沒有任何一次執行會假設自己是第一次。
7. **由使用者呼叫** —— 它絕不自行啟動。

### 支援範圍

| Host | 狀態 |
| --- | --- |
| Claude Code | 正式支援 |
| Codex、Gemini CLI（透過 `shipwright/agents/openai.yaml`） | 已提供 manifest，**尚未實測** |
| 其他 | 不支援 |

| Provider | 狀態 |
| --- | --- |
| GitHub | 正式支援 |
| GitLab、Bitbucket、Azure DevOps、Gitea | 不支援 |

給非 Claude host 的 manifest 放在 skill 目錄**內部**，所以複製 `shipwright/` 就是完整安裝。
這份 README 不會在實測之前宣稱任何 host 可用。

### 不負責的事

決定版本號。修改專案設定裡的版本號或 build number。merge pull request。部署。
上架 App Store。繞過 branch protection。從 commit subject 猜測 release notes。
Monorepo 與 multi-package 發版。讓你的 repository 改用它沒在用的格式。

### Roadmap

- **v1.0** —— 本次發布：user-invoked、agent-neutral、兩種發版流程、測試框架。
- **v1.1** —— 在真實 repository 上驗證 Codex 與 Gemini CLI；增加測試情境；
  支援用 [skillpod](https://github.com/g761007/skillpod-cli) 安裝。
- **v2.0** —— 若 GitLab 或 Bitbucket 有實際需求，再做 provider 抽象化。

v1.0 之後的內容都不構成承諾。

### 參與貢獻

歡迎 issue 與 pull request。兩條沒有商量空間的規則：確認關卡不得移除，
commit subject 永遠不得成為內容來源。

### 授權

MIT —— 見 [LICENSE](LICENSE)。
