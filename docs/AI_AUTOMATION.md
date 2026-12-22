# AI 開発フロー自動化ツールの導入ガイドライン

本リポジトリでは、ソースコード（Docker イメージ・CLI ツール）を公開しています。それだけでなく、最新の生成 AI を活用した開発フローの自動化と最適化を試験的に導入し、プロトタイプとして検証する目的を持っています。
公開 GitHub リポジトリにおいて、無料で利用可能なツール・サービスを積極的に導入しています。

## CI/CD で利用するサービスのポリシー

本リポジトリの CI/CD（GitHub Actions を含むすべての自動化ワークフロー）では、**公開 OSS リポジトリ向けに無料で利用可能なサービスのみ**を利用します。AI エージェントを含む自動化ツールが新たなサービスを CI に組み込む際は、以下のルールを必ず守ってください。

- **禁止**: 無料枠を超えると課金が発生する従量課金型 API（例: 各種 LLM プロバイダの API キーを要求するもの）を、CI のワークフローへ組み込むこと。
- **禁止**: 利用に有料プランへの加入や有料ライセンスを必要とするサービスを CI に組み込むこと。
- **禁止**: 上記に該当する API キーやトークンを `Secrets` として要求する Workflow を新規追加すること。
- **許可**: GitHub Marketplace の公開 OSS リポジトリ向け無料プラン、GitHub App の公開 OSS リポジトリ向け無料利用枠、および完全無料の Action のみ。
- **必須**: 本リポジトリは GitHub Actions の「Allowed actions」設定を `selected` にしており、GitHub 製・認証済みクリエイター製・および明示的に許可リストへ登録した Action だけが実行できます。許可されていない Action を `uses:` に指定したワークフローは、ジョブが 1 つも起動しないまま `startup_failure` で終了します（PR のチェック一覧にも現れないため、見落としやすい点に注意してください）。サードパーティ製の CLI ツールを利用したい場合は、Action を追加するのではなく、公式リリースのバイナリを SHA256 で検証してから実行するローカルの composite action（`.github/actions/setup-*`）として実装してください。
- **必須**: ワークフローのトリガーに `pull_request_target` を使わないでください。GitHub は 2026-12-02 から、Actions のイベントポリシーを明示していない公開リポジトリに対し、このイベントを既定のポリシーで禁止しています（[Securely using pull_request_target](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target#default-policy-for-pull_request_target)）。禁止されたワークフローは、許可されていない Action と同じく、ジョブが 1 つも起動しないまま `startup_failure` で終了します。本リポジトリでも 5 本のワークフローが 2026-12-03 から止まっていました（#493）。PR を契機に書き込みを伴う処理は `pull_request` で起動し、ジョブに `if: github.event.pull_request.head.repo.full_name == github.repository` を付けて、同一リポジトリのブランチからの PR に限定してください。フォークからの PR では `GITHUB_TOKEN` が読み取り専用になり、書き込みが失敗するためです。
- **必須**: PR で新たな CI サービスを追加する場合は、PR 説明文に「公開 OSS リポジトリで無料利用可能であること」「課金が発生しないこと」を明示してください。あわせて、それを確認できる公式の料金プランやドキュメントの URL を提示すること。
- **例外**: 上記ポリシーから外れる導入を検討する場合は、PR を作成する前に Issue で提案し、リポジトリオーナーの明示的な承認を得てください。承認のない有料サービス導入 PR はクローズされます。

### GitHub Models 廃止に伴う AI ワークフローの撤去（2026-09）

GitHub Models の推論 API は 2026年7月30日付けで完全に retired（廃止）されており、現在は 410 を返します（[廃止の予告](https://github.blog/changelog/2026-07-01-github-models-is-being-fully-retired-on-july-30-2026/) / [廃止完了の告知](https://github.blog/changelog/2026-07-30-github-models-is-now-retired/)）。

```text
##[error]410 GitHub Models is temporarily unavailable as part of a scheduled retirement brownout.
```

上記のエラーメッセージ本文は GitHub 側の文言をそのまま引用しているため "temporarily" と記載されていますが、公式アナウンス上は恒久的な廃止です。

この API には `actions/ai-inference` を利用する 7 本のワークフローが依存していました。移行先を調査した結果、上記の CI/CD ポリシーを満たす代替の推論プロバイダは見つかりませんでした。

- `actions/ai-inference` v3 は推論バックエンドが GitHub Copilot 専用へ変更されており、Copilot のライセンスと PAT の Secrets 登録が必要です。
- Groq / Google AI Studio / OpenRouter などは無料枠を提供していますが、いずれも LLM プロバイダの API キーを Secrets へ登録する必要があります。

そのため LLM 推論を前提とした自前ワークフローからは撤退し、責務を次のとおり再配置しました（#157 / #159）。

| ワークフロー                                                                     | 撤去後の扱い                                                                      |
| :------------------------------------------------------------------------------- | :-------------------------------------------------------------------------------- |
| `ai-issue-summarizer.yml`                                                        | 削除しました。`/summarize` コマンドは廃止します                                   |
| `ai-issue-responder.yml`                                                         | 削除しました。初回コントリビュータへの応答は `first-interaction.yml` が担当します |
| `ai-release-translator.yml`                                                      | 削除しました。翻訳は各自の翻訳ツールで代替します                                  |
| `ai-issue-translator.yml` / `ai-pr-translator.yml`                               | Ollama 構成で再導入しました（43・44 を参照）                                      |
| `ai-ci-failure-explainer.yml`                                                    | 削除しました。CI ログと reviewdog のインラインコメントで代替します                |
| `issue-labeller.yml`                                                             | 削除しました。Issue のラベルは手動で付与します                                    |
| `pr-policy-checker.yml`                                                          | LLM 推論を使わない決定的な実装へ置き換えました（後述の 23 を参照）                |

AI によるコードレビューは、GitHub App として稼働している CodeRabbit が担当します。

#### この事例から得た運用方針

- CI の自動化は、正規表現・`gh` CLI・既存の無料 Action で実現できる範囲を優先し、外部の LLM 推論に依存させないでください。
- 無料で提供されている外部の推論サービスは、提供終了とともに機能ごと失われます。自前ワークフローの中核をそこへ置かないでください。
- `continue-on-error: true` を付けたステップの後段を `steps.<id>.outcome == 'success'` で条件分岐する構成は、サイレント障害を生みます。推論が失敗してもステップの `conclusion` は `success` になる一方で `outcome` は `failure` のままなので、後続ステップは `skipped` となり、ジョブ全体は `success` で終わります。本リポジトリでも、CI が緑のまま 2026年7月30日から 2026年9月まで無言で停止していました。

以下に、現在導入されている主要な自動化ツール（AI ツールおよび従来の CI/CD ツールを含む）とその目的、および機能させるために必要な手動の事前設定手順を記載します。

## 導入ツール一覧

### textlint (技術文書向けルール)

- **目的**: 日本語ドキュメント（Markdownなど）の品質を保つため、技術文書向けのルールセット（`textlint-rule-preset-ja-technical-writing`）で文章の校正を自動で行います。
- **設定ファイル**: `.textlintrc.json`, `.github/workflows/lint.yml`（`textlint` ジョブ）
- **特徴**: `textlint-rule-preset-ja-technical-writing` を用いてテクニカルライティングの観点から文章の問題を自動検出します。読点の多用や長すぎる文などを対象とし、reviewdog連携によりPRの変更箇所に直接インラインコメントで指摘します。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions（`lint.yml` の `textlint` ジョブ）で自動的に実行されます。

### 1. PR-Agent / Qodo Merge (廃止 / 撤去済み)

- **状況**: **撤去しました。** `.pr_agent.toml` は 2026-09 に削除しています。
- **理由**: 「公開リポジトリは無料」という前提で導入していましたが、これは誤りでした。Qodo には恒久的な無料プランがなく（[公式料金ページ](https://www.qodo.ai/pricing/) の FAQ に `We don't offer a permanent free tier` と明記）、無料で使えるのは 14 日間のトライアルか、審査制の [Qodo for Open Source](https://docs.qodo.ai/open-source-program) のみです。後者の条件は「公開 GitHub リポジトリであること」「star 200 以上、または Organization 内に star 200 以上の公開リポジトリが 1 つ以上あること」「継続的にメンテナンスされていること」「利用ポリシーの遵守」で、本リポジトリは star 数が条件に届いていません。
- **実際に起きたこと**: トライアル終了後、`qodo-code-review` bot は PR に `Qodo reviews are paused because the subscription is no longer active` とだけ投稿する状態になりました。
- **自己ホスト版も不可**: OSS 実装の [`The-PR-Agent/pr-agent`](https://github.com/The-PR-Agent/pr-agent) は Qodo のホスト型サービスとは別物です。README にも `It is not the Qodo offering for open-source projects.` と明記されています。採用できない理由は構成によって異なります。
  - **ホスト型 LLM 構成（OpenAI / Anthropic / Gemini など）**: README のクイックスタートおよび GitHub Actions のサンプルは `OPENAI_KEY` を必須の環境変数として要求します。本リポジトリは従量課金 API キーの CI 組み込みを禁止しているため採用できません。
  - **ローカル LLM 構成（Ollama など）**: LiteLLM 経由で `ollama/...` モデルを指定でき、この構成では LLM の API キーは不要です。技術的には公開リポジトリの無料ランナー上でも動かせます。ただし PR-Agent は PR のレビューや修正提案を行うため、CI の runner 上のローカル LLM を PR レビューに使うことは AGENTS.md の 5.6 で禁止（MUST NOT）しています。許可（MAY）されるのは Secrets 不要の Issue 翻訳・軽微なタグ付け・PR のタイトルと本文の翻訳（2026-10-28 オーナー承認）に限ります。
- **再導入を禁止する理由**: (1) Qodo のホスト型サービスに恒久的な無料プランがなく、本リポジトリは OSS 無料枠の条件（star 200 以上）を満たさない。(2) AI コードレビューという機能が CodeRabbit と重複しており、二重にレビューコメントが付く。(3) 従量課金 API キーを CI に組み込まない、というリポジトリ方針に反する。
- **代替**: AI コードレビューは CodeRabbit に一本化します。

### 2. CodeRabbit

- **目的**: AI ベースの bot レビュアーとして、インサイトに富んだコードレビューします。セキュリティの脆弱性やコーディング規約の違反などを検出します。
- **設定ファイル**: `.coderabbit.yaml`
- **特徴**: プロジェクト全体への影響や、ドキュメント・テストコードとの整合性を厳格にチェックします。
- **事前設定**:
  1. GitHub App として [CodeRabbit](https://github.com/apps/coderabbitai) をインストールしてください（公開 OSS リポジトリは無料）。
  2. プロジェクトのダッシュボードからリポジトリを有効化し、適切な権限を付与してください。

### 3. Sweep AI

- **目的**: Issue の内容に基づき、AI がリポジトリ全体をコンテキストとして読み込み、自動でコードを修正し、Pull Request を作成する自律型エージェントです。
- **設定ファイル**: `sweep.yaml`
- **特徴**: 日本語でのやり取り、プロジェクト固有の Lint（shellcheck, shfmt, hadolint）の遵守、セキュリティ観点でのコード修正を自動で行います。
- **注意**: Sweep AI は JetBrains IDE 向けのコーディングアシスタントへ方針転換したため、GitHub App としての提供は終了しています（インストールページ `github.com/apps/sweep-ai` は削除済み）。本リポジトリの `sweep.yaml` は設定として残っていますが、現在は機能しません。公式サイト `sweep.dev` は名前解決できなくなっているため、リンクは張りません。
- **事前設定**:
  1. 新規のインストールはできません。

### 4. Bloop AI (AIコード検索エンジン)

- **目的**: リポジトリ全体をインデックス化し、自然言語による検索やコードベースに関する質問を可能にします。
- **設定ファイル**: `.bloopignore`
- **特徴**: 開発者がコードの目的や構造を簡単に把握できるようになり、新規参画時のオンボーディングなどをサポートします。
- **注意**: Bloop AI は 2026 年 4 月にサービスを終了しました。GitHub App およびホスト型サービスは提供されておらず、本リポジトリの `.bloopignore` は設定として残っていますが、現在は機能しません。ソースコードは [BloopAI](https://github.com/BloopAI) にてコミュニティ管理の OSS として公開されています。
- **事前設定**:
  1. 新規のインストールはできません。

### 5. Repomix (LLM 向けリポジトリコンテキスト生成)

- **目的**: AI アシスタントや LLM に対して、リポジトリ全体の構造や主要なコードを読み込ませます。そのためのコンテキストファイル（XML）を自動生成します。
- **設定ファイル**: `.github/workflows/repomix.yml`
- **特徴**: リポジトリの最新状態を常に Artifact（`repomix-output`）として提供します。また、`repomix.config.json` により、LLM向けにプロジェクト独自のカスタムインストラクションを付与しています。GitHub Pages で `llms.txt` を公開する構成は撤去しました（13 を参照）。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動実行されます。

### 6. OSSF Scorecard (サプライチェーンセキュリティ・品質評価)

- **目的**: 業界標準の品質・セキュリティ評価ツールを利用して、公開リポジトリの継続的なセキュリティスキャンと品質チェック（トークン権限、ブランチ保護、テストの有無など）を行います。
- **設定ファイル**: `.github/workflows/scorecard.yml`
- **特徴**: GitHub の Code Scanning アラートと連携し、セキュリティベストプラクティスへの準拠状況を自動的に評価・可視化します。
- **事前設定**:
  1. 特に追加の App インストールは不要ですが、GitHub の Code Scanning の機能を有効化していることを確認してください。

### 7. DeepSource (廃止 / 撤去済み)

- **状況**: **撤去しました。** `.deepsource.toml` は 2026-10 に削除しています。
- **撤去の理由**: 設定ファイルと本ドキュメントの記述だけが残り、稼働を確認できませんでした。2026-10-03 時点で、直近にマージした 15 件の Pull Request のヘッドコミットに DeepSource の check suite は 1 件も付いていません（#275）。
- **再導入する場合**: `AGENTS.md` 4.1 の確認手順（公開 OSS リポジトリで恒久的に無料であることを公式の料金ページで確認する）を実施し、根拠 URL を本ドキュメントへ記載してください。撤去前の記述にあった「公開 OSS リポジトリは無料」は、根拠 URL を伴っていませんでした。
- **代替**: シェルスクリプトは ShellCheck と shfmt、Dockerfile は Hadolint と Dockle が検査します。

### 8. Mend Renovate (依存更新の自動化)

- **目的**: GitHub Actions / npm / pip / Docker / pre-commit のフックなどの依存関係を検出し、更新 PR を自動作成します。パッチ・マイナー・digest の更新は CI 通過後に自動マージします。pre-commit のフックと Trivy（`security.yml` と `docker-build.yml` の `TRIVY_VERSION`）は例外で、自動マージしません。pre-commit のフックは、CI が `.pre-commit-config.yaml` を実行せず、CI の成功が更新後のフックの動作確認にならないためです。Trivy は、新しい版を使う `trivy-fs` と Docker Build の 2 ジョブのうち、`trivy-fs` が `main` の必須チェックではないためです。また、リリース自体の改ざんは checksum で検出できません。
- **設定ファイル**: `.github/renovate.json`
- **経緯**: 過去に稼働実績のない `renovate.json` を削除し、Dependabot (`.github/dependabot.yml`) に一本化していましたが（#199）、#222 で Dependabot から Renovate へ再度移行しました。`.github/dependabot.yml` は削除済みで、依存更新は現在 Renovate に一本化されています。
- **特徴**: `minimumReleaseAge` により、公開直後のバージョンを一定期間取り込まないようにできます。`vulnerabilityAlerts` は待機期間の対象外とし、脆弱性修正は即時 PR にします。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub App [Mend Renovate](https://github.com/apps/renovate) は既にインストール済みです（公開リポジトリは無料）。

### 9. Release Please (GitHub App 構成。廃止 / 撤去済み)

- **状況**: **撤去しました。** GitHub App のトークンを使う構成の `.github/workflows/release-please.yml` は、2026-10 に削除しています。その後 `GITHUB_TOKEN` 構成で再導入しましたが、それも 2026-12 に撤去しました（46 を参照）。
- **撤去の理由**: 一度も成功していませんでした。2026-05-29 の導入から 2026-10-03 までの 154 回の実行は、すべて失敗しています（#274）。2026-06-04 以降は GitHub App のトークンを使う構成でしたが、参照する Secret（`RELEASE_PLEASE_APP_ID` / `RELEASE_PLEASE_APP_PRIVATE_KEY`）が登録されていませんでした。指定していた `release-type: node` も、`package.json` を持たない本リポジトリには合っていません。この間、GitHub Release は 1 件も作られていません。
- **再導入の条件**: 46 の「再導入の条件」を満たしてください。

### 10. Devcontainer (開発環境のコード化)

- **目的**: 開発環境を Docker コンテナとして定義し、チーム全体や AI エージェントが同一の環境で開発・テストを行えるようにします。
- **設定ファイル**: `.devcontainer/devcontainer.json`
- **特徴**: GitHub Codespaces、Cursor、Windsurf、Roo Code (Cline) などのモダンな IDE や AI アシスタントと連携します。これにより、すぐにテストやLintが実行可能なコンテキストを提供します。
- **事前設定**:
  1. 特に追加の設定は不要ですが、Devcontainer に対応した IDE（VS Code, Cursor など）で「Reopen in Container」を選択して起動してください。

### 11. Continue.dev (AI コーディングアシスタント)

- **目的**: オープンソースの AI アシスタントである Continue を活用し、リポジトリ固有のコンテキストを考慮したコード生成や質問対応を行います。
- **設定ファイル**: `.continuerc.json`（リポジトリ直下。`.continue/config.json` は存在しません）
- **特徴**: 開発者のエディタ内で、ローカルおよびクラウドのLLMを用いてコードの補完やチャットベースのサポートを提供します。
- **使用モデル**:
  - チャット: Anthropic の `claude-sonnet-4-6` と OpenAI の `gpt-4o`
  - タブ補完: Ollama の `starcoder2:3b`
- **事前設定**:
  1. VS Code や Cursor などの拡張機能として [Continue](https://continue.dev/) をインストールしてください（Devcontainer では自動で導入されます）。
  2. リポジトリの `.continuerc.json` は Continue のワークスペース設定（Legacy 形式）で、`mergeBehavior: merge` によりユーザー個人の設定へ統合されます。`config.yaml` を使っている環境で適用されるかは Continue のバージョンや設定により異なります。反映されない場合は、同じモデルを `~/.continue/config.yaml` へ直接追加してください。
  3. Anthropic / OpenAI のモデルを使う場合は、各プロバイダの API キーを取得し、Continue の設定画面またはユーザー個人の Continue 設定ファイルで指定してください。使わないモデルの設定は不要です。
  4. Ollama の補完を使う場合は、[Ollama](https://ollama.com/) をインストールして起動したうえで、`ollama pull starcoder2:3b` でモデルを取得してください。
- **注意**: API キーやその他の認証情報を `.continuerc.json` を含むリポジトリ内のファイルへ絶対に保存・コミットしないでください。この設定は開発者のローカル環境専用で、CI では実行されません。

### 12. StepSecurity Harden-Runner (CI/CD サプライチェーンセキュリティ)

- **目的**: GitHub Actions 実行時の予期せぬ外部通信を監視・遮断し、サプライチェーン攻撃（依存関係の改ざんによる情報漏洩など）を防止します。
- **設定ファイル**: 各種ワークフロー（例: `.github/workflows/docker-build.yml` など）
- **特徴**: 2024年以降の CI/CD セキュリティのトレンドである egress 通信の制限を無料で実現します。
- **事前設定**:
  1. ワークフローに追加された `step-security/harden-runner` アクションにより自動的に適用されます。

### 13. LLM SEO / GEO (AI検索エンジン最適化。廃止 / 撤去済み)

- **状況**: **撤去しました。** `.github/workflows/repomix-pages.yml` は 2026-12 に削除しています。このワークフローは、Repomix で `llms.txt`・`llms-full.txt`・`robots.txt`・`sitemap.xml` を生成して GitHub Pages で公開し、IndexNow に更新を通知する構成でした。
- **撤去の理由**: 一度も成功していませんでした。2026-05-30 の導入から 2026-12-13 までの 354 回の実行は、342 回が失敗、12 回が取り消しで、成功は 0 回です（#492）。GitHub Pages が有効になっておらず、公開のステップ（`actions/deploy-pages`）が毎回 404 で失敗していました。IndexNow の通知に使う変数 `INDEXNOW_KEY` も登録されていませんでした。
- **再導入の条件**: ワークフローを追加する PR をマージする前に、GitHub Pages を有効にしてください。Pages の有効化は genzouw.com の Terraform の管理外のため、`gh api -X POST repos/genzouw/trim-text/pages -f build_type=workflow` で有効にします。有効になったことは、`gh api repos/genzouw/trim-text` の `has_pages` が `true` であることで確かめます。IndexNow に通知する場合は、Actions の変数 `INDEXNOW_KEY` も登録します。
- **代替**: リポジトリのコンテキスト（XML）は、5 の Repomix が Artifact として生成します。

### 14. Aider (AI ペアプログラミング)

- **目的**: ターミナル上で動作するAIペアプログラミングツールとして、コードの変更、リファクタリング、バグ修正を対話的に行います。
- **設定ファイル**: `.aider.conf.yml`
- **特徴**: コマンドラインから直接LLMと連携し、自動コミットや Lint 実行（`auto-lint`）をサポートします。
- **事前設定**:
  1. ローカル環境に Aider をインストールしてください（例: `pip install aider-chat`）。
  2. 利用する LLM の API キー（例: `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`）を環境変数に設定して実行してください。

### 15. Roo Code (旧 Cline) / Windsurf (AI IDE アシスタント)

- **目的**: VS Code 拡張機能や専用 IDE を通じて、自律型の AI エージェントとしてタスクを処理します。
- **設定ファイル**: `.clinerules`, `.windsurfrules`
- **特徴**: エディタ内でプロジェクトのコンテキストを理解し、ファイルの作成・編集、コマンドの実行を自律的に行います。
- **事前設定**:
  1. VS Code に [Roo Code](https://github.com/RooCodeInc/Roo-Code) 拡張機能（リポジトリはアーカイブ済みで、VS Code Marketplace からも取り下げられています）をインストールするか、[Windsurf IDE（現 Devin Desktop）](https://devin.ai/desktop) をインストールしてください。
  2. 各拡張機能・IDE 内の設定画面から、利用する LLM のプロバイダと API キーを設定してください。

### 16. gitStream (PR Pipeline Automation)

- **目的**: Pull Requestの規模に応じたレビュー時間の見積もり（ETR）算出や、ドキュメントのみの変更の自動承認など、継続的マージ（Continuous Merge）を自動化します。
- **設定ファイル**: `.cm/gitstream.cm`, `.github/workflows/gitstream.yml`
- **特徴**: リポジトリの運用ルールをコードとして定義し（Policy-as-Code）、レビュアーの負担軽減とマージまでのリードタイム短縮を実現します。
- **事前設定**:
  1. GitHub App として [gitStream](https://github.com/apps/gitstream-cm) をリポジトリにインストールしてください（公開リポジトリは無料）。
  2. インストール後、ダッシュボードからリポジトリを連携させてください。

### 17. Lychee (Link Checker)

- **目的**: ドキュメント（Markdown など）内のリンク切れを自動的に検出し、メンテナンス漏れを防ぎます。
- **設定ファイル**: `.github/workflows/lychee.yml`
- **特徴**: AI を使用しない従来の静的リンクチェッカーです。高速でオープンソースであり、公開リポジトリ向けの Action として無料で利用可能です。`cron` スケジュール実行により、定期的に外部リンクの生存確認も行います。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 18. textlint (日本語の文章校正)

- **目的**: 日本語のドキュメント（Markdown など）に対して、JTF 日本語標準スタイルガイドなどの技術文書向けルールに基づいた校正を自動で行います。
- **設定ファイル**: `.textlintrc.json`, `.github/workflows/lint.yml`（`textlint` ジョブ）
- **特徴**: npm から実行可能な静的解析ツールであり、レビューコメントを自動化することで日本語の品質・一貫性を保ちます。公開リポジトリ向けの Action として無料で利用可能です。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

## CI/CD との連携

Renovate によるマイナー・パッチ・digest バージョンの更新などは、自動でマージが行われるように設定されています。pre-commit のフックと Trivy の更新は自動マージの対象外で、人がマージします。Trivy を対象外にするのは、新しい版を使う 2 ジョブのうち `trivy-fs` が `main` の必須チェックでなく、リリース自体の改ざんは checksum で検出できないためです。
リリース PR の自動作成（Release Please）は撤去しています（9・46 を参照）。

## プルリクエスト作成時の注意事項

これらの AI ツールは、プルリクエストの概要（Description）やコミットメッセージをコンテキストとして活用します。そのため、PULL_REQUEST_TEMPLATE を踏まえ、**「なぜこの変更をしたか」を日本語で明確に記述**してください。

### 19. textlint (日本語の文章校正ツール)

- **目的**: Markdown などのドキュメントを対象に、日本語の技術文書向けのルール (JTF 日本語標準スタイルガイドなど) に従った静的な文章校正をします。
- **設定ファイル**: `.textlintrc.json`, `.github/workflows/lint.yml`（`textlint` ジョブ）
- **特徴**: 表記ゆれや句読点の誤り、長すぎる文などを自動検出し、読みやすく統一感のある日本語ドキュメントの維持に貢献します。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 20. Semantic Pull Request (Pull Request タイトル検証)

- **目的**: Pull Request のタイトルが [Conventional Commits](https://www.conventionalcommits.org/) の形式になっているかをチェックし、コミット履歴の形式を揃えます（`AGENTS.md` 11 章）。
- **設定ファイル**: `.github/workflows/semantic-pr.yml`（検査の実体は [genzouw/ci-workflows](https://github.com/genzouw/ci-workflows) の reusable workflow `semantic-pr.yml`）
- **特徴**: `amannn/action-semantic-pull-request` を使用して PR タイトルを検証します。コミットが 1 つだけの PR では、コミットメッセージも検証します。rebase merge ではコミットメッセージがそのまま main に入り、`commitlint.yml` は Renovate の PR を検査しないためです。タイトルを読むだけで書き込みを伴わないため、`pull_request` で起動し、フォークからの PR も検証できます。公開 OSS リポジトリ向けの Action として無料で利用可能です。
- **事前設定**:
  1. 特に追加の設定は不要です。Pull Request 作成時・編集時に GitHub Actions 上で自動的に実行されます。

### 21. Woke (インクルーシブ言語 Linter)

- **目的**: ドキュメントやコード内に非インクルーシブな表現（主従関係を表す旧来の用語や、許可・拒否リストの旧称など）が含まれていないか静的にチェックします。
- **設定ファイル**: `.github/workflows/lint.yml`（`woke` ジョブ）
- **特徴**: オープンソースのCLIツールである `woke` を利用し、非インクルーシブな言葉を検出した際に `reviewdog` と連携して PR に自動でインラインコメントを投稿します。外部APIキーを必要とせず、完全無料で動作します。
- **事前設定**:
  1. 特に追加の設定は不要です。`.github/workflows/lint.yml`（`woke` ジョブ）を通じて GitHub Actions 上で自動実行されます（組み込みの `GITHUB_TOKEN` を使用します）。

### 22. GenAI Issue Labeller (廃止 / 削除済み)

- **状況**: **削除しました。** `.github/workflows/issue-labeller.yml` は 2026-09 に削除しています。
- **削除の理由**: 2 つの理由が重なり、このワークフローは一度も成功していませんでした。1 つ目は、利用していた `pelikhan/action-genai-issue-labeller` がサードパーティ製で「Allowed actions」の許可リストに登録されておらず、ジョブが起動しないまま `startup_failure` で終了し続けていたことです。2 つ目は、ラベルの推定が GitHub Models の推論 API に依存していたことです。
- **代替**: Pull Request のラベル付けは `actions/labeler`（`.github/workflows/labeler.yml`）が担当します。Issue のラベルは手動で付与してください。

### 23. PR Policy Checker (PR 説明文のポリシー検査)

- **目的**: Pull Request の説明文が `.github/PULL_REQUEST_TEMPLATE.md` の必須項目を満たしているかを検査し、不足があれば PR コメントとジョブサマリで指摘します。
- **設定ファイル**: `.github/workflows/pr-policy-checker.yml`, `.github/scripts/check-pr-policy.sh`, `tests/check-pr-policy.bats`
- **特徴**: 判定はすべて文字列一致・正規表現による決定的な処理で、LLM 推論を使いません（`AGENTS.md` 4.1）。検査するのは次の項目です。
  - 必須（不足するとジョブが失敗します）
    1. 「概要 (Summary)」「変更内容 (Changes)」「検証手順 (Verification Steps)」の各節に、テンプレートの記入例コメントを除いた記述があること。
    2. 「コスト方針のセルフチェック (公開 OSS)」の全項目がチェック済みであること。
    3. 「新規ツールの採用 (AGENTS.md 4.1)」に、「新規に採用していない」のチェック、または 4.1 の 4 項目すべてのチェックと `根拠 URL:` への URL の記入があること。
    4. 差分が新規ツールの採用を含む PR では、4.1 の 4 項目すべてのチェックと `根拠 URL:` への URL の記入があること。「新規に採用していない」の申告だけでは通りません。新規ツールの採用とみなすのは、`.github/workflows/` と `.github/actions/` 配下への YAML ファイルの新規追加と、同じ配下の既存ファイルへの新しいアクションの `uses:` の追加です（バージョンの更新は含みません）。差分から検査するのはこの項目だけです。
  - 警告（ジョブは失敗しません）
    1. スクリプトへ差分を渡さずに実行した場合、必須の 4 を検査せずにスキップしたこと。ワークフローは常に差分を渡すため、CI では出ません。
- **注意**: Renovate などの Bot が作成する PR はテンプレートに沿わないため、検査の対象外です。また、フォークからの PR では `GITHUB_TOKEN` が読み取り専用になりコメントを投稿できないため、結果はジョブサマリにのみ出力します。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 24. AI CI Failure Explainer (廃止 / 削除済み)

- **状況**: **削除しました。** `.github/workflows/ai-ci-failure-explainer.yml` は 2026-09 に削除しています。CI 失敗時のログ解析を GitHub Models の推論 API に依存していたためです。
- **代替**: 失敗の原因は GitHub Actions のジョブログで確認してください。Lint の指摘は reviewdog が Pull Request へインラインコメントとして投稿します。

### 25. AI Issue Translator (GitHub Models 版は廃止 / Ollama 構成で再導入)

- **状況**: GitHub Models 版の `.github/workflows/ai-issue-translator.yml` は 2026-09 に削除しました。翻訳を GitHub Models の推論 API に依存していたためです。その後、Ollama 構成で再導入しています（43 を参照）。

### 26. AI PR Translator (GitHub Models 版は廃止 / Ollama 構成で再導入)

- **状況**: GitHub Models 版の `.github/workflows/ai-pr-translator.yml` は 2026-09 に削除しました。翻訳を GitHub Models の推論 API に依存していたためです。あわせて `.github/zizmor.yml` の `dangerous-triggers` 抑止エントリも削除しています。その後、Ollama 構成で再導入しています（44 を参照）。

### 27. Dockle (コンテナイメージ Linter)

- **目的**: Dockerイメージに対して、CIS（Center for Internet Security）ベンチマークなどのベストプラクティスに基づいた静的解析し、セキュリティリスク（rootユーザーでの実行、不必要な権限、不要なポートの公開など）を検出します。
- **設定ファイル**: `.github/workflows/docker-build.yml`
- **特徴**: HadolintがDockerfileの構文やベストプラクティスをチェックし、Trivyが脆弱性をスキャンするのに対して、Dockleはビルドされた「イメージそのもの」の構成やセキュリティベストプラクティスをチェックします。本体の [goodwithtech/dockle](https://github.com/goodwithtech/dockle)（Apache License 2.0）は公開OSSであり、外部のSaaSや有料APIキーを必要とせず、課金も発生しません。公式リリースのバイナリを SHA256 検証したうえで直接実行します（`.github/actions/setup-dockle`）。
- **事前設定**:
  1. 特に追加の設定は不要です。`.github/workflows/docker-build.yml` の `build` ジョブを通じて GitHub Actions 上で自動実行されます（イメージビルドの重複を避けるため、スモークテストや Trivy のイメージスキャンと同一ジョブに集約しています）。

### 28. actions/stale (Stale Issue/PRの自動クローズ)

- **目的**: 一定期間活動のない Issue および Pull Request を自動的に検出し、通知（ラベル付与）後、さらに動きがなければ自動でクローズします。これによりリポジトリの健全性を保ちます。
- **設定ファイル**: `.github/workflows/stale.yml`
- **特徴**: GitHub 公式が提供する `actions/stale` を利用しています。組み込みの `GITHUB_TOKEN` を用いて GitHub API 経由で Issue/PR のリスト取得・ラベル付与・クローズをするため、外部の有料 LLM API 等を利用せず、公開 OSS リポジトリで完全に無料で利用できます。
- **事前設定**:
  1. リポジトリで GitHub Actions が有効化されていることを確認してください。
  2. `.github/workflows/stale.yml` に Issues および Pull Requests への書き込み権限（`issues: write` / `pull-requests: write`）が付与されていることを確認してください。

### 29. AI Issue Responder (廃止 / 削除済み)

- **状況**: **削除しました。** `.github/workflows/ai-issue-responder.yml` は 2026-09 に削除しています。初回応答の生成を GitHub Models の推論 API に依存していたためです。
- **代替**: 初回コントリビュータへの挨拶は `.github/workflows/first-interaction.yml`（後述の「35. 初回コントリビュータへの自動挨拶」）が担当しており、機能が重複していました。Issue の内容に応じた一次対応はメンテナーが手動で行います。

### 30. editorconfig-checker (EditorConfig 検証)

- **目的**: プロジェクト全体のコードのインデント、改行コード、末尾の空白などのフォーマットが `.editorconfig` ファイルの定義に準拠しているかを自動的に検証します。
- **設定ファイル**: `.editorconfig`, `.github/workflows/lint.yml`, `.github/actions/setup-editorconfig-checker/action.yml`
- **特徴**: `editorconfig-checker` をローカルにダウンロードして実行し、結果を `reviewdog` を通じて PR にコメントとして通知します。外部 SaaS や API キーへの依存がなく、公開リポジトリで完全に無料で動作します。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 31. AI Issue Summarizer (廃止 / 削除済み)

- **状況**: **削除しました。** `.github/workflows/ai-issue-summarizer.yml` は 2026-09 に削除しています。議論の要約を GitHub Models の推論 API に依存していたためです。
- **代替**: `/summarize` コマンドは廃止します。Pull Request の変更内容の要約は CodeRabbit が投稿します。

### 32. AI Release Translator (廃止 / 削除済み)

- **状況**: **削除しました。** `.github/workflows/ai-release-translator.yml` は 2026-09 に削除しています。リリースノートの翻訳を GitHub Models の推論 API に依存していたためです。
- **代替**: ありません。リリースノートを自動生成する仕組みもありません（Release Please は撤去済み。46 を参照）。必要なら日本語で手書きします。

### 33. typos (高速スペルチェッカー)

- **目的**: リポジトリ全体のドキュメントやコードに含まれるスペルミスを高速に検知します。Rust 製のバイナリとして提供されるため、依存関係のインストールが不要で CI の実行時間を短縮できます。
- **設定ファイル**: `.typos.toml`
- **特徴**: `crate-ci/typos` を利用し、`reviewdog` と連携して PR に自動でインラインコメントを投稿します。cspell のような「辞書に無い語を全て疑う」方式ではなく、既知の誤字→正字の対応表に載った語だけを指摘する方式のため、未知の識別子や固有名詞を誤検知しにくく、許可リストの管理コストがほぼ不要です。偽陽性を1行だけ抑制したい場合は該当行末に `# typos:ignore`（または `// typos:ignore`）を付けます。ファイル単位で除外したい場合は `.typos.toml` の `[files]` セクションの `extend-exclude` に対象を追加します。
- **事前設定**:
  1. 特に追加の設定は不要です。`.github/workflows/lint.yml` の `typos` ジョブを通じて GitHub Actions 上で自動実行されます（組み込みの `GITHUB_TOKEN` を使用します）。

### 34. GitHub Actions Cache Cleanup (PRキャッシュの自動クリーンアップ)

- **目的**: プルリクエストがクローズ（マージまたは破棄）された際に、そのプルリクエストに関連づけられた不要な GitHub Actions キャッシュを自動的に削除します。これにより、リポジトリのキャッシュ容量（既定の無償容量10GB。リポジトリや組織の設定で変更可能）の圧迫やメインブランチのキャッシュの意図せぬ eviction を防ぎます。
- **設定ファイル**: `.github/workflows/cleanup-caches.yml`
- **特徴**: `pull_request` イベントの `closed` をトリガーとして動作し、GitHub CLI (`gh cache delete`) を使用してキャッシュを削除します。対象は同一リポジトリのブランチからの PR だけです。フォークからの PR では `GITHUB_TOKEN` が読み取り専用になりキャッシュを削除できないため、そのキャッシュは GitHub の自動削除（7 日間未使用または容量超過）に任せます。マージコンフリクトが残ったまま閉じた PR のキャッシュも、同じく自動削除に任せます。`pull_request` のワークフローは、コンフリクトのある PR では起動しないためです（[Events that trigger workflows](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request)）。外部の有料 LLM API キーなどを必要とせず、完全無料で動作します。認証には組み込みの `GITHUB_TOKEN` を使用します。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 35. 初回コントリビュータへの自動挨拶

- **目的**: はじめて Issue を作成したコントリビュータに対して、感謝のメッセージ（日本語）を自動的に投稿します。コミュニティへの参加を歓迎し、円滑なコミュニケーションを促進します。
- **設定ファイル**: `.github/workflows/first-interaction.yml`
- **特徴**: 当初は GitHub 公式の [`actions/first-interaction`](https://github.com/actions/first-interaction) の利用を検討しました。しかし固定 SHA 時点の実装には、`with:` 入力キーの区切り文字の不一致により常に失敗する不具合がありました。そのため採用を見送り、GitHub CLI ([`gh api`](https://cli.github.com/manual/gh_api) / [`gh issue comment`](https://cli.github.com/manual/gh_issue_comment)) で投稿者ごとの Issue 件数を数える最小実装に置き換えています。組み込みの `GITHUB_TOKEN` のみを使用し、外部サービスや API キーに依存しません。そのため [GitHub Actions の料金プラン](https://docs.github.com/en/billing/concepts/product-billing/github-actions)上、公開 OSS リポジトリで完全に無料で利用可能です。
- **注意**: はじめての Pull Request への挨拶は 2026-12 に廃止しました（#493）。外部の投稿者の Pull Request はフォークから来ますが、`pull_request` ではフォークの Pull Request にコメントを投稿できません。`pull_request_target` は、公開リポジトリでは GitHub の既定のポリシーにより禁止されています。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 36. テスト結果のPRインライン表示 (Publish Unit Test Results)

- **目的**: CI (bats) で実行したユニットテストの結果を JUnit 形式で出力し、その結果を GitHub Actions の UI や Pull Request のコメントとして分かりやすく表示します。そのため、開発者が CI ログを深く追うことなく、テストの成功・失敗・スキップの詳細を即座に把握できます。
- **設定ファイル**: `.github/workflows/test.yml`, `.github/workflows/test-results.yml`
- **特徴**: GitHub Actions のエコシステムで広く使われている [EnricoMi/publish-unit-test-result-action](https://github.com/EnricoMi/publish-unit-test-result-action) を利用しています。この Action は外部サービスへのデータ送信や外部APIキーを必要とせず、組み込みの `GITHUB_TOKEN` ( `checks: write`, `pull-requests: write` 権限 ) を使用して GitHub 上に直接結果を書き込みます。完全無料で動作し、既存のコード品質チェックツールやPR要約ツールと機能が重複することなく、純粋にテスト結果の可視化を担います。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 37. Taplo (TOML Linter)

- **目的**: プロジェクト内の `.toml` ファイル (例: `.typos.toml` など) の構文エラーを静的解析します。
- **設定ファイル**: `.github/workflows/lint.yml`, `.github/actions/setup-taplo/action.yml`
- **特徴**: オープンソースで Rust 製の TOML ツールキットである [tamasfe/taplo](https://github.com/tamasfe/taplo) (MIT License) を利用します。外部の SaaS や API キーへの依存がなく、公開リポジトリで完全に無料で動作します。
- **事前設定**:
  1. 特に追加の設定は不要です。`.github/workflows/lint.yml` の `taplo` ジョブを通じて GitHub Actions 上で自動実行されます。

### 38. Biome (JSON リンター／フォーマッター)

- **目的**: プロジェクト内の `.json` および `.jsonc` ファイルの静的解析およびフォーマットを行います。
- **設定ファイル**: `biome.json`, `.github/workflows/lint.yml`, `.github/actions/setup-biome/action.yml`
- **特徴**: Node.js や `package.json` への依存がなく、Rust 製の単一バイナリとして動作する [Biome](https://biomejs.dev/) (MIT License / Apache License 2.0) を利用します。Prettier や ESLint の代替として JSON を高速に処理し、外部の SaaS や API キーへの依存なく、公開リポジトリで完全に無料で動作します。
- **事前設定**:
  1. 特に追加の設定は不要です。`.github/workflows/lint.yml` の `biome` ジョブを通じて GitHub Actions 上で自動実行されます。

### 39. Renovate Config Validator (Renovate 設定の検証)

- **目的**: プロジェクト内の Mend Renovate の設定ファイル (`.github/renovate.json`) の構文やスキーマが正しいかを静的に検証します。
- **設定ファイル**: `.github/workflows/renovate-config-validator.yml`（[`genzouw/ci-workflows`](https://github.com/genzouw/ci-workflows) の reusable workflow を呼び出すスタブ）
- **特徴**: Renovate 公式の npm パッケージである `renovate` に同梱される `renovate-config-validator` CLI を利用し、不正な設定によって Renovate による自動更新が停止するのを未然に防ぎます。本番の Mend Renovate App と同じ repo config として、`--strict --no-global` で検証します。検証ロジックと `renovate` のバージョンは ci-workflows 側で管理します。API キーや外部 SaaS への登録は不要で、npm レジストリから取得した CLI をランナー上で実行するため、完全に無料で動作します。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動実行されます。

### 40. free-policy (コスト方針違反の検出)

- **目的**: `AGENTS.md` 4 章・5.1 のコスト方針に反する CI 設定を、PR と `main` への push の両方で検出します。
- **設定ファイル**: `.github/workflows/free-policy.yml`（[`genzouw/ci-workflows`](https://github.com/genzouw/ci-workflows) の reusable workflow を呼び出すスタブ）
- **特徴**: 判定は `grep` と `awk` による決定的な処理で、LLM 推論を使いません。外部の SaaS にも接続せず、Secrets も不要なため、完全に無料で動作します。検出ロジックは ci-workflows 側で管理します。
  - 検出するもの
    1. 許可リストに無い `secrets.*` の参照と `secrets: inherit`。許可リストは `GITHUB_TOKEN` とスタブの `allowed_secrets` です。
    2. 従量課金の API キーを示す変数名（`*_API_KEY` / `*_API_TOKEN` / `*_SECRET_KEY`、および LLM プロバイダ名の付いた鍵や URL）。
    3. 課金可能な LLM / 検索 API のホスト名（`api.openai.com` など）。
  - 走査対象は `.github/` 配下の YAML / JSON、ルート直下の Renovate 設定、composite action の定義（`action.yml`）です。README や `docs/` は対象外です。コメント行も走査するため、コメントに書いた参照例も検出されます。
  - 有料プランを要する SaaS かどうかのような意味的な判断は検出しません。そちらは `AGENTS.md` 4.1 の確認手順とレビューで担保します。
- **許可リスト (`allowed_secrets`)**: 次の 1 つだけを許可しています。GitHub 自身の資格情報で、課金 API には繋がりません。

  | 名前                         | 許可する根拠                                                         |
  | :--------------------------- | :------------------------------------------------------------------- |
  | `REVIEWDOG_GITHUB_API_TOKEN` | reviewdog が `GITHUB_TOKEN` を受け取る環境変数名です（`lint.yml`）。 |

- **検出されたときの対応**:
  1. まず、検出された参照そのものを取り除けないかを検討してください。有料 SaaS の鍵（`SONAR_TOKEN` など）や LLM プロバイダの鍵は、許可リストと行内マーカーのどちらにも足しません（#271）。検査を通すために例外を足すのではなく、該当のワークフローを撤去します。
  2. 課金を伴わない正当な参照が誤検知された場合に限り、該当行へ `free-policy: allow <理由>` を含むコメントを付けて除外します。
     ただし、プロバイダ名付きの鍵名や課金可能な API のホスト名を含む行、動的な添字と `secrets` コンテキスト全体の参照は、
     マーカーを付けても除外されません。条件は [ci-workflows README の「段階導入と例外」](https://github.com/genzouw/ci-workflows#段階導入と例外) を参照してください。
  3. 同じ名前を複数箇所で参照する GitHub 自身の資格情報は、スタブの `allowed_secrets` へ追加します。追加するときは、上の表に名前と根拠を追記してください。
- **注意**:
  - `free-policy / Free-only policy check` は `main` の必須チェックです。失敗している間はマージできません。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動実行されます。

### 41. OSV-Scanner (依存パッケージの脆弱性スキャン)

- **目的**: リポジトリ内の lockfile（`.github/markdownlint/package-lock.json` など CI 用ツールの依存を含む）を [OSV](https://osv.dev/) のデータベースと照合し、既知の脆弱性を検出します。
- **設定ファイル**: `.github/workflows/osv-scanner.yml`、除外設定は各 lockfile と同じディレクトリの `osv-scanner.toml`
- **特徴**: [google/osv-scanner](https://github.com/google/osv-scanner)（Apache License 2.0）は公開 OSS で、API キーや Secrets を必要とせず、課金も発生しません。`push` / `pull_request` に加えて週 1 回の定期実行があります。脆弱性情報はコードを変更しなくても増えるため、**何も変更していない `main` で突然失敗することがあります**。
- **PR と `main` の検査範囲**: PR では、base と PR のスキャン結果を比べ、その PR が新しく持ち込んだ脆弱性だけで失敗させます。無関係な PR が、新しく公開された脆弱性で赤くならないようにするためです。手順は `google/osv-scanner-action` の `osv-scanner-reusable-pr.yml` と同じです。許可アクション一覧にある `osv-scanner-action` と `osv-reporter-action` で組んでいます。既存の脆弱性は、`main` への push と週次スキャンが全件検査して拾います。除外の検査（`check-ignores` ジョブ）は PR でも実行します。
- **検出されたときの対応**（上から順に検討します）:
  1. 修正版があれば、依存を更新します。Renovate の PR を待たずに更新して構いません。
  2. 間接依存で、直接依存の更新を待てない場合は、`package.json` の `overrides` で修正版へ固定します。
  3. 修正版が無い場合に限り、影響を評価したうえで `osv-scanner.toml` の `[[IgnoredVulns]]` で除外します。除外は、その lockfile と同じディレクトリの `osv-scanner.toml` に書き、他の lockfile へ効かないようにします。
- **`overrides` を外す条件**: `.github/markdownlint/package.json` の `overrides` は、親パッケージの更新を待たずに修正版を取り込むための固定です。
  - `markdownlint` 側の固定版は `package.json` が唯一の正で、ここには版を書きません（Renovate が `overrides` を更新しても文書がずれないようにするためです）。
  - 削除の条件は、`package-lock.json` に入る版の親パッケージが、`overrides` に書かれた現在の版以上を含む範囲を宣言したことです。親の宣言が `package.json` の版より古い版を含むだけの状態で削除すると、修正の入っていない旧版に戻るため、削除しません。
  - 対象は次の間接依存です。
    - `katex`: `micromark-extension-math` 経由です。`^` 指定のため、同じ minor の patch 修正は `lockFileMaintenance` で取り込まれます。次の minor は、Renovate が `overrides` を更新する PR で取り込みます。
    - `markdown-it`: `markdownlint-cli2` 経由です（CVE-2026-111759 ほか）。
    - `re2js`: `markdownlint` 経由です（CVE-2026-116795 / GHSA-gg6h-894w-4m9c）。
    - `smol-toml`: `markdownlint-cli2` 経由です。
- **`glob` の `overrides`**: `.github/textlint/package.json` の `glob` は `textlint` 経由の間接依存で、14.0.9 に固定しています（GHSA-c6wh-w8c3-cv3g / GHSA-qxr8-q827-836c）。修正版は 14.0.6 以上で、13 系には出ていません。`textlint` は `^13.0.7` を宣言しているため、宣言範囲の外へ出す固定です。`glob` だけが依存する `minimatch` も、この固定で修正版の 11 系（GHSA-c859-jr93-m5j4 / GHSA-g3hv-75wg-m249 の修正を含む 11.0.8 以上）になります。`textlint` が 14.0.6 以上を含む範囲を宣言したら、`overrides` を削除します。
- **除外のルール**（`.github/scripts/check-osv-ignores.sh` が CI で検査します）:
  - `reason` は必須です。依存経路、修正版が無いと確認した日付、本リポジトリで悪用されたときの影響を書きます。
  - `ignoreUntil` は必須で、183 日以内の日付にします。期限の無い除外は、修正版が出たあとも検知を止め続けるため禁止です。
  - 期限を過ぎると CI が失敗します。修正版があれば更新して除外を削除し、無ければ影響を再評価して期限を延ばします。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動実行されます。

### 42. Dive (Docker Image Analyzer)

- **目的**: Docker イメージの各レイヤーの内容を分析し、イメージの効率性や不要なファイルの存在を検出してイメージサイズの最適化に役立てます。
- **設定ファイル**: `.github/workflows/docker-build.yml`, `.github/actions/setup-dive/action.yml`
- **特徴**: オープンソースで Go 製のツールである [wagoodman/dive](https://github.com/wagoodman/dive) (MIT License) を利用します。外部の SaaS や API キーへの依存がなく、公開リポジトリで完全に無料で動作します。`CI=true` を付けて実行すると、リポジトリ直下の `.dive-ci` のルールで合否を判定します。`.dive-ci` が無い場合は Dive の既定しきい値（`lowestEfficiency: 0.9` / `highestUserWastedPercent: 0.1`）が適用されます。
- **採用しているしきい値**: 現状のイメージは efficiency 62.97% / 無駄なバイト数 約 12 MB / userWastedPercent 148.7% で、既定値を満たしません。原因は `Dockerfile` の `apk upgrade` が `/usr/lib/libcrypto.so.3` などのベースイメージのファイルを上書きし、2 レイヤー分の重複が出ることです。構成を変えずに解消できないため、`.dive-ci` で `lowestEfficiency: 0.5` / `highestWastedBytes: 16MB` とし、現状を許容したうえで悪化だけを検知します。`highestUserWastedPercent` は Dive が 0〜1 の比率しか受け付けず、現状値 1.4874 は上限 1.0 でも許容できないため `disabled` にして判定から外します（範囲外の値は設定エラーとなり CI が失敗します）。ビルドの失敗を避けるための `continue-on-error` は、失敗が見えなくなるため使いません（AGENTS.md §4.2）。重複を解消できたら、`highestUserWastedPercent` を有効に戻し、しきい値を段階的に既定値へ近づけます。
- **事前設定**:
  1. 特に追加の設定は不要です。`.github/workflows/docker-build.yml` の `build` ジョブを通じて GitHub Actions 上で自動実行されます。

### 43. AI Issue Translator (Ollama)

- **目的**: 新しく作成された Issue のタイトルと本文を、ローカル LLM を用いて日本語に自動翻訳し、コメントとして投稿します。
- **設定ファイル**: `.github/workflows/ai-issue-translator.yml`
- **特徴**: GitHub-hosted runner 上で直接 [Ollama](https://ollama.com/) を起動し、軽量モデル (`qwen2.5:0.5b`) を利用して推論します。外部の LLM プロバイダの API に依存せず、API キー（Secrets）も必要としないため、公開リポジトリで完全に無料で動作します。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 44. AI PR Translator (Ollama)

- **目的**: 新しく作成された Pull Request のタイトルと本文を、ローカル LLM を用いて日本語に自動翻訳し、コメントとして投稿します。
- **設定ファイル**: `.github/workflows/ai-pr-translator.yml`
- **特徴**: GitHub-hosted runner 上で直接 [Ollama](https://ollama.com/) を起動し、軽量モデル (`qwen2.5:0.5b`) を利用して推論します。外部の LLM プロバイダの API に依存せず、API キー（Secrets）も必要としないため、公開リポジトリで完全に無料で動作します。`pull_request` で起動し、同一リポジトリのブランチからの PR だけを翻訳します。フォークからの PR では `GITHUB_TOKEN` が読み取り専用になり、コメントを投稿できないためです。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 45. AI Issue Labeller (Ollama)

- **目的**: 新しく作成された Issue のタイトルと本文を、ローカル LLM を用いて自動で分類し、適切なラベル (`bug` / `enhancement` / `question` / `documentation` のいずれか) を付与します。`duplicate` と `invalid` は誤判定が投稿者への拒否と受け取られるため、自動付与の対象外です。
- **設定ファイル**: `.github/workflows/ai-issue-labeller.yml`
- **特徴**: GitHub-hosted runner 上で直接 [Ollama](https://ollama.com/) を起動し、軽量モデル (`qwen2.5:0.5b`) を利用して推論します。外部の LLM プロバイダの API に依存せず、API キー（Secrets）も必要としないため、公開リポジトリで完全に無料で動作します。AGENTS.md の 5.6 で許可された「軽微なタグ付け」にあたるため、自動化が許可されています。
- **事前設定**:
  1. 特に追加の設定は不要です。GitHub Actions 上で自動的に実行されます。

### 46. Release Please (GITHUB_TOKEN 構成。廃止 / 撤去済み)

- **状況**: **撤去しました。** `.github/workflows/release-please.yml` は 2026-12 に削除しています。2026-11 に #397 で、`googleapis/release-please-action` を `GITHUB_TOKEN` で動かす構成として再導入していました。
- **撤去の理由**: 一度も成功していませんでした。再導入から 2026-12-13 までの 88 回の実行は、すべて失敗しています（#492）。原因は、リポジトリ設定 "Allow GitHub Actions to create and approve pull requests" が無効のままだったことです。リリース PR の作成が、`GitHub Actions is not permitted to create or approve pull requests` で拒否されていました。この設定（`can_approve_pull_request_reviews`）は genzouw.com の Terraform が `actions_can_approve_pull_request_reviews` で管理しており、本リポジトリの変更だけでは有効にできません。失敗する前の段階で、毎回 `contents: write` の権限で `release-please--branches--main` ブランチへコミットしていました。リリースの公開先も無く、GitHub Release は 1 件も作られていません。
- **再導入の条件**: 次の 3 点を満たしてください。
  1. `release-type` を本リポジトリの構成（bash スクリプトと Dockerfile）に合うもの（`simple` など）にする。
  2. リリース PR を作成できるトークンを用意し、ワークフローを追加する PR をマージする前に有効であることを確かめる。`GITHUB_TOKEN` を使う場合は、genzouw.com の Terraform で `actions_can_approve_pull_request_reviews = true` を適用します。`gh api repos/genzouw/trim-text/actions/permissions/workflow` の `can_approve_pull_request_reviews` が `true` になったことを確かめてから、マージします。GitHub App を使う場合は、Secret の登録を確認したうえで、スタブの `allowed_secrets` と 40 章の表へ名前を追記します（9 を参照）。
  3. リリース PR の必須チェックの扱いを決める。`GITHUB_TOKEN` で作成した PR は、他のワークフローを起動しません。`main` のブランチ保護には必須ステータスチェックがあるため、リリース PR のチェックは待ち状態のままになります。リリース PR のブランチへ人が空コミットを push するか、管理者権限（`enforce_admins` は無効）でマージする必要があります。
- **代替**: ありません。タグと GitHub Release は作成していません（最後のタグは 2020-02 の `v1.0.3`）。

### 47. GHCR へのコンテナイメージの公開

- **目的**: CI で検査した Docker イメージを、`main` への push のたびに GitHub Container Registry（GHCR）の `ghcr.io/genzouw/trim-text` へ公開します。README の利用例はこのイメージを指します。Docker Hub の `genzouw/trim-text` は 2020 年 2 月から更新していません。
- **設定ファイル**: `.github/workflows/docker-build.yml`（`publish` ジョブ）
- **特徴**: `publish` ジョブはイメージを再ビルドしません。`build` ジョブが Trivy・Dockle・container-structure-test・Dive・`tests/tt.bats`（イメージの BusyBox で実行）・スモークテストにかけたイメージを artifact で受け取り、ダイジェストの一致を確かめてから `sha-<コミットの先頭 7 桁>` のタグで push します。`latest` のタグは、実行のコミットが `main` の先頭と一致するときだけ付けます。古い実行を再実行したときに、`latest` が `main` より古いイメージへ戻らないようにするためです。push の後は認証なしでレジストリへ問い合わせ、push した各タグが検査したイメージのダイジェストを指すことを確かめます。公開したダイジェストは、ジョブサマリに `ghcr.io/genzouw/trim-text@sha256:…` の形で出力します。
- **リリースのタグ**: Docker Hub にある `1.0.0`〜`1.0.3` のような、リリースのバージョンのタグは付けません。公開は `main` への push の実行だけで行います。ワークフローが `GITHUB_TOKEN` で作ったタグの push は、新しいワークフローの実行を起動しません（[Triggering a workflow from a workflow](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow#triggering-a-workflow-from-a-workflow)）。このため、Release Please（前述の 46）のように `GITHUB_TOKEN` でリリースのタグを作る構成では、タグの push を起動の条件に足しても、リリースに合わせて公開できません。特定の版に固定するときは、`sha-<コミットの先頭 7 桁>` のタグか、ジョブサマリに出したダイジェストを指定します。
- **費用と権限**: 認証には組み込みの `GITHUB_TOKEN` を使い、新しい Secret は要りません。`packages: write` は `publish` ジョブだけに付け、PR の実行には渡しません。[GitHub Packages の課金のドキュメント](https://docs.github.com/en/billing/managing-billing-for-your-products/managing-billing-for-github-packages/about-billing-for-github-packages)のとおり、公開パッケージの利用は無料です（"GitHub Packages usage is free for public packages."）。
- **失敗の通知**: Actions の失敗通知は実行を起動したユーザーにだけ届き、`main` への push の多くは `renovate[bot]` が起動するため、オーナーには届きません。そこで `notify-failure` ジョブが、`main` への push で `build` か `publish` が失敗または打ち切りになったとき（後続の push による取り消しは除く）に Issue を作り、オーナーを assignee にします。`ci: Docker Build が main で失敗しています…` の題名の Issue が未解決で残っていれば、新しく作らずコメントを足します。同時に 2 つの実行が走っても Issue が重複しないよう、このジョブは専用の concurrency グループで直列に動きます。`issues: write` はこのジョブだけに付け、Secret と外部サービスは使いません。復旧したら、この Issue は手動で閉じます。
- **公開しない実行**: PR と週次の schedule 実行、fork の `main` への push では、検査だけを行い、公開しません。schedule 実行は、その時点で作り直したイメージを Trivy にかけ、公開中のイメージは検査しません。公開中のイメージは、次の `main` への push の実行まで作り直されません。このため、schedule 実行が成功していても、作り直したイメージでは直っている脆弱性が、公開中のイメージには残っていることがあります。
- **事前設定**:
  1. 初回の公開の後、パッケージの visibility が Public であることを確認します。非公開のままだと、`publish` ジョブの「Verify published image without credentials」が失敗します。その場合は、パッケージの Package settings で visibility を Public に変更します。Public にしたパッケージは、private に戻せません（[Configuring a package's access control and visibility](https://docs.github.com/en/packages/learn-github-packages/configuring-a-packages-access-control-and-visibility)）。変更の後は、`main` の最新の実行の失敗したジョブを artifact の保持期間（1 日）のうちに再実行するか、次の `main` への push を待ちます。それより古い実行を再実行しても、公開されるのは `sha-<コミットの先頭 7 桁>` のタグだけで、`latest` は変わりません。再実行は同じ concurrency グループに入るため、進行中の `main` への push の実行を取り消します。進行中の実行が終わってから再実行します。
  2. 本リポジトリと紐づかない同名のパッケージが既にある場合、`GITHUB_TOKEN` での push は拒否されます。そのパッケージの Package settings の「Manage Actions access」で、本リポジトリに Write の権限を付与します。

### 48. ランナーが割り当てられなかったジョブの自動再実行

- **目的**: GitHub-hosted ランナーの不足で失敗した `Test` ワークフローのジョブを、自動で再実行します。`macos-latest` のジョブは必須チェックです。そのため、ランナーが割り当てられないだけで、人が再実行するまで PR をマージできなくなります。
- **設定ファイル**: `.github/workflows/rerun-unacquired-jobs.yml`, `.github/scripts/rerun-unacquired-jobs.sh`, `tests/rerun-unacquired-jobs.bats`
- **再実行の条件**: 失敗したすべてのジョブが、ステップを 1 つも実行しておらず、`The job was not acquired by Runner` の注釈を持つ場合だけ、失敗したジョブを再実行します。テストの失敗が 1 つでもあれば、再実行しません。同じブランチに新しい実行がある場合も、その実行を取り消さないように見送ります。
- **上限に達したとき**: 再実行は最大 3 回です。それでも割り当てられなければ、`Rerun Unacquired Jobs` の実行が失敗し、理由をジョブサマリに出します。[GitHub のステータスページ](https://www.githubstatus.com/)を確かめ、時間を置いて `gh run rerun <run id> --failed` で再実行してください。
- **費用と権限**: 組み込みの `GITHUB_TOKEN` だけを使い、`actions: write` をこのジョブに付けます。Secret と外部サービスは使いません。[GitHub Actions の課金のドキュメント](https://docs.github.com/en/billing/concepts/product-billing/github-actions)のとおり、公開リポジトリでの標準ランナーの利用は無料です。
- **事前設定**:
  1. 特に追加の設定は不要です。`workflow_run` のワークフローは既定ブランチの内容で動くため、`main` へマージするまで変更は反映されません。
