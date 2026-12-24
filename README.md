# LogReview

An empirical study of logging statement evolution, reviewer feedback, and automated defect detection in open-source software code reviews

## Enable PowerShell scripts in VS Code on Windows

In VS Code, open **Terminal → New Terminal** and select **PowerShell**. If script execution is disabled, run the following command to allow locally created `.ps1` scripts to run for your Windows account.

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

Confirm if prompted. This setting persists across PowerShell sessions for your account.
