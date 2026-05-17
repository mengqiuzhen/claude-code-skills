---
name: clash-proxy
description: |
  所有需要访问外网（PyPI、npm、GitHub、curl 等）的软件包安装和网络操作都必须通过此 Skill 处理。
  Trigger when: pip install, npm install, git clone (external repos), curl/wget external URLs, or any network operations that need proxy.
  也用于网络故障诊断：命令行报 ProxyError、SSLError、ConnectionRefused 时使用此 Skill。
---

# Clash Proxy

本机 Clash 代理监听 `http://127.0.0.1:7890`。核心问题：**PowerShell 不会自动继承 bashrc 或 Claude Code settings.json 中设置的 HTTP_PROXY 环境变量**，所以每个新 PowerShell 进程都需要手动设置。

## 故障排查铁律

网络操作失败时，**必须按顺序**执行，不得跳步：

1. 检查 Clash 是否在运行
2. 设置代理环境变量
3. 执行网络操作
4. 若失败，使用回退方案（镜像站）

## Step 1: 检查 Clash

```powershell
netstat -an | findstr 7890
```

- 看到 `LISTENING` → Clash 在运行，继续 Step 2
- 没有 `LISTENING` → 告诉用户："Clash 没有在运行，请先启动 Clash 客户端。启动后等 3-5 秒再试。"

## Step 2: 设置代理环境变量 + 执行

**所有网络命令都需要在前面设置这 3 个环境变量**（一行写完）：

```powershell
$env:HTTP_PROXY="http://127.0.0.1:7890"; $env:HTTPS_PROXY="http://127.0.0.1:7890"; $env:NO_PROXY="localhost,127.0.0.1,api.deepseek.com,*.cn,*.com.cn"
```

### pip install

```powershell
$env:HTTP_PROXY="http://127.0.0.1:7890"; $env:HTTPS_PROXY="http://127.0.0.1:7890"; $env:NO_PROXY="localhost,127.0.0.1,api.deepseek.com,*.cn,*.com.cn"; python -m pip install <packages> --trusted-host pypi.org --trusted-host files.pythonhosted.org
```

`--trusted-host` 是必须的——Python 3.10 的 pip 22.x 在代理下频繁出现 SSL EOF 错误。

### npm install

```powershell
$env:HTTP_PROXY="http://127.0.0.1:7890"; $env:HTTPS_PROXY="http://127.0.0.1:7890"; npm install
```

npm 会自动读取环境变量中的代理，无需额外配置。如果特别慢，用淘宝镜像（见回退方案）。

### git clone (外网仓库)

```powershell
$env:HTTP_PROXY="http://127.0.0.1:7890"; $env:HTTPS_PROXY="http://127.0.0.1:7890"; git clone https://github.com/xxx/yyy.git
```

git 需要显式配置才能走代理。首先设置：

```powershell
git config --global http.proxy http://127.0.0.1:7890
git config --global https.proxy http://127.0.0.1:7890
```

clone 完成后恢复（**必须恢复，否则影响后续直连操作**）：

```powershell
git config --global --unset http.proxy
git config --global --unset https.proxy
```

### curl / Invoke-WebRequest

```powershell
curl -x http://127.0.0.1:7890 https://example.com -I --connect-timeout 10
```

## Step 3: 回退方案（代理失败时）

如果 Clash 在运行但命令仍然失败：

### pip → 清华镜像

```powershell
$env:no_proxy="*"; python -m pip install -i https://pypi.tuna.tsinghua.edu.cn/simple --trusted-host pypi.tuna.tsinghua.edu.cn <packages>
```

### npm → 淘宝镜像

```powershell
npm install --registry https://registry.npmmirror.com
```

### git clone → gitee 镜像

```powershell
git clone https://gitee.com/mirrors/<repo-name>.git
```

## 关键规则

- **NO_PROXY 必须包含 `api.deepseek.com`**——DeepSeek API 在墙内，走代理反而断开
- **不要用 `--proxy` 参数**——pip 的 `--proxy` 参数在某些版本有 bug，环境变量方式更可靠
- **不要跳过 Step 1**——90% 的 ProxyError 都是因为 Clash 没在运行，不要像之前的 agent 那样试 9 种 pip 参数
