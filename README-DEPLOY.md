# 部署说明（本仓库相对上游 TrendRadar 的改动）

上游：<https://github.com/sansan0/TrendRadar> v6.12.0，GPL-3.0。
本目录是**部署副本**，只改配置与工作流，不动业务代码，方便以后跟上游同步。

## 一、改了哪些东西

| 位置 | 改动 | 原因 |
|---|---|---|
| `.github/workflows/crawler.yml` | **整份重写** | 上游带「7 天试用闸门」，满 7 天会自动 `gh workflow disable`；且上游不提交也不持久化数据，fork 后直接跑会缺数据 |
| 同上 | 删除试用期检查步骤 | 否则你不手动跑 "Check In" 就会在一周后静默停摆 |
| 同上 | 不 commit `output/*.db` | SQLite 是二进制，每轮提交会让仓库每天涨几十 MB；改为无状态运行 |
| 同上 | 报告构建产物直接推 Cloudflare Pages | 不走 git，仓库保持干净；也避免 GitHub Pages 在国内慢 |
| `config/config.yaml` | 平台 11 → 6（微博/知乎/百度/头条/澎湃/财联社） | 单轮 30 秒内抓完，少一个超时就少一次失败 |
| 同上 | 关 RSS、联网搜索、AI 分析、AI 翻译 | Actions 上少四个外部依赖，也不烧 token |
| 同上 | `notification` 的通用 Webhook 改注释为微信通道 | token 走 Secrets，不落盘 |
| 同上 | `storage.backend: local`、`max_news_per_keyword: 8` | 显式声明；避免单个霸榜话题吃掉整条消息 |
| `.gitignore` | 新增 | 上游没有，容易把 `output/`、`secrets.env` 提交上去 |
| `scripts/*.ps1` | 新增 | 本地验证 + 一键写 Secrets |

## 二、三步上线

```powershell
# 1) 登录 GitHub（只需一次；会给你一个 8 位码，去浏览器粘贴）
gh auth login

# 2) 建仓库并推送（脚本会顺带装 gh 的 git 凭据）
pwsh -File scripts/init-repo.ps1 -RepoName trendradar

# 3) 写 Secrets（先把 secrets.env.example 复制成 secrets.env 并填好）
pwsh -File scripts/setup-secrets.ps1
```

推送完成后去仓库 **Actions → TrendRadar → Run workflow** 手动触发一次，看日志里有没有：

```
通用Webhook第 1/1 批次发送成功
```

## 三、拿到微信推送要填的那一行

推荐 **PushPlus**（免费 200 条/天，符合每小时级别的推送）：

1. 打开 <https://www.pushplus.plus>，微信扫码登录
2. 进「一对一推送」，复制那串 `token`
3. 填进 `secrets.env` 的 `GENERIC_WEBHOOK_TEMPLATE` 里替换 `把这里换成你的pushplus_token`
4. 重跑 `scripts/setup-secrets.ps1`

想要「不限额」就用企业微信群机器人（`WEWORK_*` 那两行），缺点是消息进群，要在群设置里绑微信才能同步到手机。

## 四、Cloudflare Pages 加速

1. <https://dash.cloudflare.com> → **Workers & Pages** → **Create** → **Pages** → **Upload assets**
   项目名例如 `trendradar`，创建后会得到一个 `<项目名>.pages.dev`
2. 头像 → **My Profile** → **API Tokens** → **Create Custom Token**
   权限只要 `Account` → `Cloudflare Pages` → `Edit`
3. 三个值填进 `secrets.env`：`CLOUDFLARE_API_TOKEN` / `CLOUDFLARE_ACCOUNT_ID` / `CLOUDFLARE_PROJECT_NAME`
4. 重跑 `setup-secrets.ps1`，下次 Actions 运行就会把报告推到 `https://<项目名>.pages.dev`

> 免费额度：500 次部署/月。当前 cron 是每 2 小时一次（约 360 次/月），在额度内。
> 想更省就把 cron 改成 `17 */3 * * *`（每 3 小时，约 240 次/月）。

## 五、改内容去哪儿

| 想改什么 | 改哪个文件 |
|---|---|
| 关注哪些词 | `config/frequency_words.txt`（默认是一套通用词，**强烈建议换成你自己的**） |
| 看哪些平台 | `config/config.yaml` → `platforms.sources` |
| 推送频率 | `.github/workflows/crawler.yml` 的 `cron` |
| 推送哪些区块 | `config/config.yaml` → `display.regions` |
| 每个词最多几条 | `config/config.yaml` → `report.max_news_per_keyword` |

## 六、排查

| 现象 | 原因 / 处理 |
|---|---|
| Actions 成功但没收到微信 | 先看日志有没有「所有批次发送完成」；有就是在 PushPlus 侧被限流或 token 错。用 `scripts/run-local.ps1` 在本地复现 |
| `没有找到 index.html` | `storage.formats.html` 被关了 |
| Pages 部署被跳过 | 三个 Cloudflare Secret 缺任意一个就会跳过（见日志 `ℹ️ ... 跳过部署`） |
| 想本地先看效果 | `pwsh -File scripts\run-local.ps1 -NoPush`，然后打开 `output\index.html` |
