# 录屏分镜脚本（内部用，发布前可删）

目标：**20 秒内录完，剪成 10 秒 GIF，能一眼看懂「它会拦下调用、要你确认」**。

GIF 是 README 的第一屏，也是能不能涨星的关键。不要录完整个功能，只录那一个"哦，这个有用"的瞬间。

---

## 一、开录前的准备（5 分钟，一次做好）

1. **先把环境清干净**
   - 关掉其他窗口，桌面别放文件
   - 系统外观切**浅色模式**（GIF 在浅色下更清楚，深色可以另截一张图）
   - 关掉通知（专注模式 → 勿扰）

2. **加好测试 server**（避免录的时候手忙脚乱）
   - 打开 MCP Desk → `+`
   - Name：`fake`
   - Command：`/bin/sh`
   - Arguments：
     ```
     /Users/hr/Doubao/chats/2026-12-14/new-chat-1/mcp-desk/Tests/MCPDeskCoreTests/Fixtures/fake-server.sh
     ```
   - 点 `Load tools` 确认能看到两个工具，然后**关掉重开 App**，让录制从干净状态开始

3. **确认 policy.toml 是 ask 模式**
   ```bash
   cat ~/.mcp-desk/policy.toml
   ```
   `[default] mode = "ask"` 就对了。如果之前勾过「记住」，把 `fake` 那段删掉。

4. **窗口尺寸固定**：把主窗口拉到约 **1000×700**，位置固定在屏幕中间偏上。窗口大小中途不能变，否则 GIF 会跳。

5. **录制工具二选一**
   - **Kap**（推荐，`brew install --cask kap`）：直接录窗口，自带裁剪和 GIF 导出
   - **QuickTime**：`文件 → 新建屏幕录制`，选区域，录完用下面的命令转 GIF

---

## 二、分镜（严格按顺序，一步不多）

| 时间 | 画面 | 动作 |
|---|---|---|
| 0–2s | 主窗口，左栏 Servers，右栏 `fake` 的详情 | 静止 1 秒，让人看清界面 |
| 2–4s | Tools 区域 | 鼠标点 `Load tools`，工具卡片出现（`read_file`、`second_tool`，带 ask 徽章和参数表） |
| 4–6s | 同上 | 停留，让参数表（PARAMETER / TYPE / REQUIRED / DESCRIPTION）看清 |
| 6–9s | 审批弹窗 | 点 `Run` → 弹窗出现，显示 `fake.read_file` → **停 2 秒**（这是最关键的一帧） |
| 9–13s | Touch ID | 手指按 Touch ID（或输入密码），弹窗关闭 |
| 13–16s | 结果 | 卡片下方出现 `ok` |
| 16–19s | 审计页 | 点左栏 `Audit`，最新一条 `allowed` 记录出现 |

**总长约 19 秒**。任何一步超过 3 秒的空白都要剪掉。

## 三、剪成 GIF

```bash
# 假设录成了 recording.mov
# 1. 裁掉多余区域（宽高改成你实际窗口大小）
ffmpeg -i recording.mov -vf "crop=1000:700:340:120,fps=15,scale=1000:-1:flags=lanczos" -an /tmp/frame.mp4

# 2. 转 GIF 并压到 5MB 以内（README 里太大加载慢，会掉 star）
ffmpeg -i /tmp/frame.mp4 -vf "fps=15,scale=1000:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128[p];[s1][p]paletteuse=dither=bayer" \
  -loop 0 docs/screenshots/approval.gif

# 3. 检查体积，超过 5MB 就降色数或帧率
ls -lh docs/screenshots/approval.gif
gifsicle -O3 --lossy=80 --colors 96 docs/screenshots/approval.gif -o docs/screenshots/approval.gif
```

## 四、还要三张静态截图

放 `docs/screenshots/`，用 `⇧⌘4` + 空格 点窗口截图即可：

| 文件名 | 内容 | 用途 |
|---|---|---|
| `approval.gif` | 上面录的那段 | README 首屏 |
| `tools.png` | 工具浏览器，参数表展开 | README「Tool browser」段落 |
| `audit.png` | 审计页，有几条不同结果的记录 | README「Audit log」段落 |
| `policy.png` | 打开 policy.toml 的编辑器截图（可选） | 说明配置方式 |

## 五、录完在 README 里启用

`README.md` 里有三个被注释掉的图片占位（搜 `<!-- 截图占位`），把对应行的注释去掉即可。

## 六、发布前的检查

- [ ] GIF ≤ 5MB，10 秒内看懂
- [ ] 截图里没有你的真实路径、账号、密钥（参数摘要已脱敏，但 server 名和路径要看一眼）
- [ ] 深浅色至少有一种是好看的
- [ ] 窗口圆角在 GIF 里没有锯齿