param([string]$branch)
git config user.name 'tricktechtok-ci'
git config user.email 'tricktechtok@users.noreply.github.com'
git checkout --orphan $branch 2>$null
if ($LASTEXITCODE -ne 0) { git checkout $branch }
git rm -rf . 2>$null | Out-Null
New-Item -ItemType Directory -Force out | Out-Null
Copy-Item C:\rec\* out\ -Force -ErrorAction SilentlyContinue
git add out
git commit -m "recordings $(Get-Date -Format o)" --allow-empty | Out-Null
git push -f origin $branch
