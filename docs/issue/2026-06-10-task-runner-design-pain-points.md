# タスクランナーの不満点と欲しい機能まとめ (= taks の動機)

- Status: idea
- Created: 2026-06-10
- Origin: 自リポ TODO (= 自分用 design seed)

## 概要

`just` / `pkf` / `Makefile` 等のタスクランナーを実用してきた中で「これがあったら」と感じる機能 4 点と、それらを満たすツール (`taks`) を自作するかの design seed をまとめる。実装着手前の動機 record。

## 背景

直近 kawaz の各種 project は `justfile` をタスクランナーとして使い、`bump-semver/justfile` を canonical reference に他リポへ展開する運用 (= `docs-structure` で明文化)。`just` は `Makefile` や `pkf` より手に馴染み、シンプルで好み。

ただし複数 project を横断する運用に進むと、`just` の制約で詰まる場面が増える。`pkf` で試した「共通基盤 + diff 上書き」の発想も、当時の実装でカバーしきれなかったが思想は有効だった。**2 つの先行品 (just / pkf) で得た知見を統合して、自分の手に最も馴染むツールを自作する**。

基本ポリシー: 他者の意見や upstream の対応に期待せず、自分が欲しいものを自分で作る (= dogfood の連鎖が結果として動いている)。

## 既存ツールへの不満

### `just` の不足

1. **「依存の成功」と「実行条件」の区別がない**

   `just` の `deps` は「これが成功しないと自分は走らない」= 必須前提。だが「B が成功したときだけ A を実行、B が失敗 (= 条件不成立) でも A は skip するだけで chain 全体は壊れない」という分岐表現がない。
   ```just
   # A は B の成功を「条件」にしたい (= B 失敗時は A skip、A 依存の C も C 本体だけ走る)。
   # 現状の just deps だと B 失敗 → A 実行不可 → C も巻き込まれる。
   A:
     ...
   B:
     ...
   ```
   shebang / `[script]` で `if` を書く回避は可能だが、script 化すると recipe 行ごとの echo が消えて debug 性が落ち、エラー時の理由 echo を自前で書く必要が出てくる。**コマンドを並べた readable な書き味を維持しながら条件分岐したい**。

2. **post-hook (= 「自分が成功したら X も走らせる」) がない**

   `deps` は pre-hook 相当 (= caller が自分の前に何を走らせるか宣言)。逆方向「自分が成功したらこれも走らせる / これを次に流す」を **callee 側から** 宣言する手段がない。
   ```just
   # build が success したら deploy も流す、を build 側に書きたい (= deploy 側に build dep を書くのとは責務逆)
   build:
     ...
   # 概念例: [on-success: deploy] のような attribute
   ```
   具体的な use case: `release.yml が success → brew upgrade` の連鎖を bump-semver で実装した経験 (= `gh-monitor watch-workflow --on-success` 経由で外部から hook、justfile 単独だと表現不可)。

3. **変数に配列が使えない**

   `just` の変数は文字列のみ。`bump-trigger-paths := ["src/", "go.mod", "go.sum"]` 相当を書けず、shell 内 embed では quote 問題で詰む。回避策 (= recipe の positional 引数 + `set positional-arguments` + `"$@"`) は 90% 解決するが、dynamic 計算した list を別 recipe に渡したい時に詰む。

4. **remote recipe import がない**

   `just` の `import` は local file のみ。共通 recipe を git repo として持ち、project 側は差分だけ書く運用ができない。`pkf` が持っていた発想。1-3 と組み合わせて使えると「言語固有の `check-version` / `check-bump` 等を共通基盤に置いて自動判定」のような構成が可能になる。

### `pkf` 経験

リモート recipe import / 共通基盤 + diff の発想は有用だった。ただし当時の実装規模 / メンテ負荷で `just` への移行を選択。今回は当時の経験を inputs として再設計する。

## 欲しい機能 (= `taks` の design goal)

上記 4 点に対応:

1. **実行条件 attribute**: 「依存が失敗してもこの recipe は skip するだけで chain 全体は通る」を宣言する記法 (= `[skip-on-fail]` 等)
2. **post-hook attribute**: callee 側から「自分が成功したらこれも走らせる」を宣言する記法 (= `[on-success: <recipe>]` 等)
3. **配列 / 構造化変数**: list / map をネイティブに扱える変数 + shell 渡し時の自動 quote
4. **remote recipe import**: git / https / OCI 経由で共通 recipe を import、project 側は overlay として差分だけ書ける

加えて (= design 検討中):

- `just` 構文との互換性 / 移行容易性 (= 既存 justfile からの段階移行を想定)
- editor support (LSP / 補完) — 自作するなら最初から
- task の dry-run / DAG 可視化
- watch mode / file-change trigger
- 並列実行制御 (= concurrency / mutex / lock)

## 設計方針: 完全自作 (= a/b/d を選ばない理由)

| 案 | 採否 | 理由 |
|---|---|---|
| a. `just` に upstream PR | 不採用 | post-hook / 配列 / remote import は重い、merge 通る保証なく、自分の design 譲歩も要 |
| b. `just` のスーパーセット (= justfile を generate) | 不採用 | 既存 ecosystem 維持の利点はあるが、`just` 構文の制約に縛られ続け、最終的に自分の design が貫けない |
| c. **完全自作** | **採用** | 2 先行品 (just / pkf) の経験を design に直接持ち込める、長期 maintenance は kawaz 既に多数の self-built tools で慣れている |
| d. `just` のまま我慢 + convention で対処 | 不採用 | 現状路線、scale で限界、design pain が解消されない |

「他をまったり期待しても成就しないことも多い」「自分が欲しいものを優先する」基本ポリシーに沿う。

## 命名

`taks` の由来 (= 3 言語偶然 pun):

- **English**: `task` の typo
- **日本語**: `takusu` (託す = 動詞「託す」、`s` 含む全体) インスパイア
- **Dutch**: 偶然「task」を意味する正規語 (= 命名後に発見)

## 言語選定

未定。要件:

- 配布が簡単 (= 単一バイナリ / シェルワンライナー install)
- 実装速度と性能のバランス
- editor / LSP 開発が現実的
- kawaz の既存スタックとの親和性

候補: Rust / Go / MoonBit / Zig など、kawaz が手に馴染むものを選ぶ予定。

## 関連

- [`just`](https://github.com/casey/just) — 出発点、design に最大の inspiration
- `pkf` / `pkfire` — 過去の自作試行 (= 共通基盤 + diff の発想元)
- `docs-structure` skill 内 `## task runner (justfile)` section — 現状の justfile canonical 運用記録
