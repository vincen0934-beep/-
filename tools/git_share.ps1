# 깃허브 받기/올리기. 깃허브_받기.bat, 깃허브_올리기.bat 이 부른다 (Windows PowerShell 5.1 에서도 돈다)
#   get  내 작업을 내 PC 에 저장하고, main 의 최신 내용을 합친다
#   put  위와 같이 합친 뒤 작업 브랜치로 올리고, main 에 합치는 요청(PR) 화면을 연다
# 어느 쪽도 main 에 직접 올리지 않고, 강제로 덮어쓰지 않는다
param([ValidateSet("get", "put")][string]$Mode = "get")

$ErrorActionPreference = "Continue"
$Repo = "https://github.com/vincen0934-beep/-"
$MaxMB = 50                                # 이보다 큰 파일은 메일로 주고받는다
$Root = Split-Path -Parent $PSScriptRoot
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false } catch {}
$OutputEncoding = New-Object System.Text.UTF8Encoding $false
Set-Location -LiteralPath $Root


function Stop-With([string]$Text) {
	Write-Host ""
	Write-Host $Text -ForegroundColor Yellow
	exit 1
}

# 화면에 보이며 실행하고, 실패하면 안내를 내고 멈춘다
function Invoke-Git([string]$Fail, [string[]]$GitArgs) {
	& git @GitArgs | Out-Host
	if ($LASTEXITCODE -ne 0) { Stop-With $Fail }
}

function Find-Git {
	if (Get-Command git -ErrorAction SilentlyContinue) { return $true }
	foreach ($d in "$env:ProgramFiles\Git\cmd", "$env:LOCALAPPDATA\Programs\Git\cmd") {
		if (Test-Path -LiteralPath "$d\git.exe") {
			$env:Path = "$d;$env:Path"
			return $true
		}
	}
	return $false
}

function Install-Git {
	if (Find-Git) { return }
	if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
		Stop-With "Git 이 없습니다. https://git-scm.com/download/win 에서 설치한 뒤 다시 실행하세요."
	}
	Write-Host "Git 이 없어서 설치합니다. 허용을 묻는 창이 뜨면 '예' 를 누르세요."
	& winget install --id Git.Git -e --source winget --accept-source-agreements --accept-package-agreements | Out-Host
	if (-not (Find-Git)) { Stop-With "Git 설치가 끝나지 않았습니다. 이 창을 닫고 다시 실행하세요." }
}

# 처음 한 번: 이 폴더를 저장소에 잇는다. 폴더의 파일은 바꾸지 않는다
# 기록은 OneDrive 가 건드리지 않도록 게임 폴더 밖(LOCALAPPDATA)에 둔다
function Connect-Repo {
	if (-not (Test-Path -LiteralPath "$Root\.git")) {
		Write-Host "이 폴더를 깃허브 저장소에 처음 연결합니다."
		$store = Join-Path $env:LOCALAPPDATA ("weakest_soul_git\" + (Get-Date -Format "yyyyMMdd-HHmmss"))
		New-Item -ItemType Directory -Force -Path (Split-Path -Parent $store) | Out-Null
		Invoke-Git "연결하지 못했습니다." @("init", "-q", "-b", "main", "--separate-git-dir", $store)
	}
	$url = & git remote get-url origin 2>$null
	if (-not $url) { Invoke-Git "연결하지 못했습니다." @("remote", "add", "origin", $Repo) }
	& git config core.quotepath false
	& git config core.longpaths true
	Write-Host "깃허브에서 최신 내용을 확인합니다."
	Invoke-Git "깃허브에 연결하지 못했습니다. 인터넷을 확인하고 다시 실행하세요." @("fetch", "-q", "--prune", "origin")
	& git rev-parse -q --verify HEAD 2>$null | Out-Null
	if ($LASTEXITCODE -ne 0) {
		# 내 파일은 그대로 두고 기준만 첫 업로드로 맞춘다. 내 폴더가 그보다 새것이면 차이가 내 작업으로 잡힌다
		$base = Find-Base
		Invoke-Git "연결하지 못했습니다." @("reset", "-q", $base)
	}
	if (-not (& git config user.name)) {
		$name = ""
		while ($name -notmatch '^[A-Za-z0-9-]+$') { $name = (Read-Host "내 깃허브 아이디 (영문)").Trim() }
		& git config user.name $name
		& git config user.email "$name@users.noreply.github.com"
	}
}

# main 의 기록 가운데 내 폴더와 가장 비슷한 시점을 찾는다. 옛 폴더를 최신 기준에 이으면
# 친구의 수정을 내가 되돌린 것처럼 보이기 때문이다
function Find-Base {
	$best = "origin/main"
	$least = [int]::MaxValue
	foreach ($c in (& git rev-list --first-parent -n 40 origin/main)) {
		if (-not (Test-Game $c)) { continue }
		& git read-tree $c
		& git update-index -q --refresh | Out-Null
		$n = @(& git diff-files --name-only).Count + @(& git ls-files --others --exclude-standard).Count
		if ($n -lt $least) { $least = $n; $best = $c }
		if ($n -eq 0) { break }
	}
	return $best
}

# 게임을 올리기 전의 빈 기록인지 가린다
function Test-Game([string]$Commit) {
	& git cat-file -e "${Commit}:project.godot" 2>$null
	return $LASTEXITCODE -eq 0
}

# 예전 도구는 처음 연결할 때 게임이 없던 옛 기록에 이어서 받기가 늘 겹쳤다. 파일은 두고 기준만 바로잡는다
function Repair-Base {
	$base = & git merge-base HEAD origin/main
	if ($base -and (Test-Game $base)) { return }
	Write-Host "처음 연결이 잘못돼 있어 바로잡습니다. 내 파일은 바꾸지 않습니다."
	$new = Find-Base
	Invoke-Git "바로잡지 못했습니다." @("reset", "-q", $new)
}

function Get-Branch { return (& git symbolic-ref -q --short HEAD) }

function Test-Dirty { return [bool](& git status --porcelain) }

function Assert-NoMerge {
	& git rev-parse -q --verify MERGE_HEAD 2>$null | Out-Null
	if ($LASTEXITCODE -eq 0) { Stop-With "끝나지 않은 합치기가 있습니다. Claude 나 친구에게 이 화면을 보여 주세요." }
	if (-not (Get-Branch)) { Stop-With "작업 브랜치가 아닙니다. Claude 나 친구에게 이 화면을 보여 주세요." }
}

# 너무 큰 파일은 올리지 않는다
function Assert-Size {
	$big = @()
	foreach ($f in (& git ls-files --modified --others --exclude-standard)) {
		$i = Get-Item -LiteralPath (Join-Path $Root $f) -Force -ErrorAction SilentlyContinue
		if ($i -and $i.Length -gt $MaxMB * 1MB) { $big += ("  {0}  ({1:N0} MB)" -f $f, ($i.Length / 1MB)) }
	}
	if ($big) {
		Stop-With ("$MaxMB MB 보다 큰 파일이 있어 멈췄습니다. 메일로 보내고, .gitignore 에 적거나 폴더 밖으로 옮긴 뒤 다시 실행하세요.`n" + ($big -join "`n"))
	}
}

# main 에는 직접 저장하지 않는다. 작업마다 브랜치 하나 (README_KO.txt)
function Save-Work([string]$Title) {
	if (-not (Test-Dirty)) { return }
	Assert-Size
	if ((Get-Branch) -eq "main") {
		$b = "work/" + (& git config user.name).Replace(" ", "-") + "-" + (Get-Date -Format "yyyyMMdd-HHmmss")
		Invoke-Git "작업 브랜치를 만들지 못했습니다." @("switch", "-q", "-c", $b)
	}
	Invoke-Git "저장하지 못했습니다." @("add", "-A")
	$msg = Join-Path ([IO.Path]::GetTempPath()) ("weakest_soul_msg_" + $PID + ".txt")
	[IO.File]::WriteAllText($msg, $Title, (New-Object System.Text.UTF8Encoding $false))
	& git commit -q -F $msg | Out-Host
	$code = $LASTEXITCODE
	Remove-Item -LiteralPath $msg
	if ($code -ne 0) { Stop-With "저장하지 못했습니다." }
}

# main 의 최신 내용을 합친다. 겹치면 합치기 전으로 되돌려 내 파일을 지킨다
function Merge-Main {
	& git merge --no-edit origin/main | Out-Host
	if ($LASTEXITCODE -ne 0) {
		$files = @(& git diff --name-only --diff-filter=U)
		& git merge --abort 2>$null
		Stop-With ("친구와 같은 곳을 고쳐서 자동으로 합치지 못했습니다. 내 파일은 그대로입니다.`n아래 파일을 Claude 나 친구와 함께 맞춰 주세요.`n  " + ($files -join "`n  "))
	}
	# 내 작업이 main 에 다 들어갔으면 main 으로 돌아간다
	if ((Get-Branch) -ne "main") {
		& git diff --quiet HEAD origin/main
		if ($LASTEXITCODE -eq 0) { Invoke-Git "main 으로 돌아가지 못했습니다." @("switch", "-q", "-C", "main", "origin/main") }
	}
}


Install-Git
Connect-Repo
Assert-NoMerge
Repair-Base

if ($Mode -eq "get") {
	Save-Work "작업 중 저장 (받기 전)"
	Merge-Main
	Write-Host ""
	Write-Host "받기 완료. 최근 변경:" -ForegroundColor Green
	& git log --no-merges -5 --format="  %an  %s" | Out-Host
	Write-Host "Godot 이 열려 있었다면 다시 불러오기를 누르세요."
	exit 0
}

if (Test-Dirty) {
	Write-Host ""
	Write-Host "올릴 변경:"
	& git status --short | Out-Host
	Assert-Size
	$title = ""
	while (-not $title) { $title = (Read-Host "무엇을 바꿨나요? 한 줄로 (예: 상점: 가격을 조금 낮춘다)").Trim() }
	$body = @()
	Write-Host "자세한 내용을 한 줄씩 적으세요. 없으면 그냥 Enter."
	while ($line = (Read-Host "-").Trim()) { $body += "- $line" }
	if ($body) { $title += "`n`n" + ($body -join "`n") }
	Save-Work $title
}
Merge-Main
$branch = Get-Branch
if ($branch -eq "main") {
	Write-Host "올릴 변경이 없습니다. main 과 같습니다." -ForegroundColor Green
	exit 0
}
Write-Host "깃허브에 올립니다. 로그인 창이 뜨면 브라우저로 로그인하세요."
Invoke-Git "올리지 못했습니다. 내 변경은 이 PC 에 저장돼 있으니 로그인과 인터넷을 확인하고 다시 실행하세요." @("push", "-q", "-u", "origin", $branch)
$page = "$Repo/compare/main...$($branch)?expand=1"
Write-Host ""
Write-Host "올리기 완료. 열리는 화면에서 Create pull request 를 누르세요." -ForegroundColor Green
Write-Host $page
if (-not $env:WEAKEST_SOUL_NO_BROWSER) { Start-Process $page }
