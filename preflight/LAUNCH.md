# preflight — 上架材料

产品目录：`C:\Users\njy76\.dsh-earn\product\preflight`
成品包：`dist/preflight-0.1.0.zip`（21,870 字节，11 个文件）
校验文件：`dist/preflight-0.1.0.sha256sum`

---

## 1. 定价

| 版本 | 价格 | 内容 |
|---|---|---|
| preflight | **$24** | 单文件工具 + README + 许可证 + 全套测试与 fixtures |
| preflight + 团队授权 | $99 | 同内容，最多 10 人公司内使用 |
| 捆绑包（后续） | $39 | preflight + 第二个工具（待做销量验证后再上） |

理由（不拍脑袋，来自 b10 的 Gumroad 实测）：$20–$49 是这个平台**实操型**开发者产品的真实成交区间；Adam Johnson 两本 $22、Alex Edwards $34.95/$59.95、picklerickursion 终端工具书 $24。低于 $19 会被当成玩具，高于 $49 就需要书级的体量。**首发用 $24，带限时 $17 的 early access 码**，让前 20 单有明确的下单理由。

## 2. 商品页文案（英文，直接粘）

**Title**
`preflight — find what breaks in your shell scripts before your users do`

**Subtitle**
`Runs your .sh under the conditions production actually gives it: interrupted, missing tools, no stdin, a path with a space, a read-only disk. 29 checks, one file, no dependencies.`

**Body**

> Your deploy script worked when you ran it by hand. Then a deploy got cancelled and left `tmp.4821/` on the box. Then `rsync` kept writing after the script exited. Then `set -e` turned out not to apply inside the pipeline.
>
> preflight is a single 900-line bash file that reads your script and then *runs* it the way it will really be run:
>
> - killed with SIGTERM halfway through — does it leave files behind that a clean run doesn't? (that leftover is what your next run trips over)
> - with an empty environment and `stdin` closed
> - with a space in the path
> - with the working directory read-only
> - with a command made to fail in the middle — does the script keep going?
>
> Then it reports what it found, with the line number:
>
> ```
> HIGH      leaks-on-signal    an interrupted run leaves state behind that a completed run does not: ./tmp.SsBEaVHZkL/state.tmp
> CRITICAL  unquoted-rm        rm with an unquoted variable: one empty variable and this line eats the current directory
> HIGH      unchecked-cd       cd with no error check: if it fails you keep running in the previous directory and act on the wrong files
> ```
>
> **29 checks**, static and dynamic: missing traps, EXIT-only traps that `dash` doesn't honour, background jobs that outlive the parent, `pipefail`, `nounset`, `curl | sh`, fixed temp paths, `mktemp` templates that are not random, `read` without `-r`, and the six run-time probes above.
>
> **What you get**
> - `preflight`, one executable file, bash + coreutils only, works offline
> - `--json` report and `--fail-on` so it can gate CI in one line
> - the acceptance suite (36 checks) and its fixtures, so you can see exactly what it is claimed to catch
> - a licence you can use at work
>
> **What it is not**: a linter that knows every bash dialect. It models bash and the POSIX `sh` your system ships as `/bin/sh`. "Nothing found" means it found nothing from its list — the README says so out loud, in the tool's own output too.
>
> Runs on Linux, macOS and Git Bash on Windows. No account, no telemetry, no network.

**Price** $24 · **Call to action** `Get preflight`

## 3. 发布清单（按顺序做）

1. 注册 Creem（个人身份，**身份证即可**，Sumsub 的 KYC 接受中国居民身份证正反面 + 人脸；提现到支付宝，单笔上限 5 万 CNY）——https://creem.io ，Payout Account 选 China。
   - ⚠️ 不选 Gumroad：官方帮助页明写中国不在银行直存名单，只能走 **PayPal**，且明确不收 Payoneer/Wise（`gumroad.com/help/article/223-payoneer-and-gumroad`）。
   - ⚠️ 不选 Lemon Squeezy：页面顶部公告 **2027-03-31 关停，已停止新注册**。
2. 建 Store，上传 `dist/preflight-0.1.0.zip`，把 §2 的文案贴进去，价格 $24，生成一个 $17 的折扣码（前 20 单）。
3. 核对 Creem 的 payout 设置：国家 = China、收款支付宝实名与身份证一致（姓名用拼音"姓 名"）。
4. 自购一笔（$24 用自己的卡或请朋友买），确认**文件真的能下载**、`sha256sum -c` 与页面上的 `dist/preflight-0.1.0.sha256sum` 一致——这是唯一能证明"卖出去了 + 钱能到账 + 买家能用"的闭环。
5. 出第一单后再补：演示 GIF（`preflight tests/fixtures/orphan.sh` 的 12 秒录屏）、以及一个免费版 `--only shebang` 的引流入口。

## 4. 已知风险与对策

| 风险 | 对策 |
|---|---|
| Creem 是中国大陆个人唯一通道里审核最快的，但**被拒后该 store 就是终局** | 上传前先把商品页补齐（产品描述、价格、退款政策、联系邮箱），别用占位内容 |
| 平台只处理"交易地间接税"，**国内个人所得税仍要自己申报** | 记账：每笔 payout 留 Creem 的对账单；金额小时先不折腾，到有明显收入再问税务 |
| 第一个产品可能真的卖不动 | 已准备第二形态：把 `tests/corpus.sh` 在 59 个真实脚本上的产出写成一篇公开报告（"我们扫了 X 个开源 shell 脚本，Y% 会漏掉 SIGTERM"），用内容引流到商品页；销量 < 3 单时先写第二篇，而不是做第二个产品 |
