# PowerShell profile (managed by chezmoi, Windows only).

# Prompt
if (Get-Command starship -ErrorAction SilentlyContinue) {
    Invoke-Expression (&starship init powershell)
}

# Directory jumping
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# Editor
$env:EDITOR = "nvim"
$env:VISUAL = "nvim"
