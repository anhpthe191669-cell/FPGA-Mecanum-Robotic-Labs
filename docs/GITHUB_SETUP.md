# Publishing the Labs on GitHub

This repository is already published. The initialization steps below are for publishing your own copy from a local folder that is not yet a Git repository. For an existing clone, skip initialization and remote creation, check `git remote -v`, and use the update workflow in section 4 if you have push access.

## 1. Create a Repository

1. Install **Git for Windows** from the official website: https://git-scm.com/download/win
2. Sign in to GitHub and select **New repository**.
3. Name your repository `FPGA-Mecanum-Robotic-Labs` and initially select **Private**.
4. Leave the options to add a README, `.gitignore`, or license unchecked. The local folder already contains a README and `.gitignore`; license selection should be reviewed separately.
5. Review distribution rights for the source code, documentation, and Gowin IP in `project/src/gowin_pll60.v` before making your copy public.

## 2. Commit the Local Folder

Open PowerShell and run the following commands. Replace the example path with your local folder:

```powershell
cd "C:\Projects\FPGA-Mecanum-Robotic-Labs"
git init -b main
git add README.md .gitignore CONTRIBUTING.md docs labs project
git status
git commit -m "Add six FPGA Mecanum robot labs"
```

On first use, Git may ask you to configure a commit name and email address. Use the identity you want to appear in the public commit history, then retry the commit:

```powershell
git config --global user.name "Your Name"
git config --global user.email "your-github-email"
```

## 3. Add a Remote and Push

Replace `<YOUR_USERNAME>` with your GitHub username:

```powershell
git remote add origin https://github.com/<YOUR_USERNAME>/FPGA-Mecanum-Robotic-Labs.git
git push -u origin main
```

GitHub will require authentication through your browser or credential manager. Do not paste access tokens into files, chats, URLs, or commits. If you added the wrong remote, inspect `git remote -v` before changing it.

## 4. Publish Later Updates

```powershell
git status
git add docs labs project README.md
git commit -m "Describe lab update"
git push
```

Open the repository on GitHub and inspect each README to check its links, tables, and English text formatting.

## Before Making Your Copy Public

- Confirm that you have permission to share the project, documentation, images, and all third-party source code.
- `project/src/gowin_pll60.v` contains a Gowin Semiconductor Corporation copyright notice. Review the Gowin IP terms before distributing it. If redistribution is not permitted, exclude that IP file from your repository and provide instructions for regenerating it with Gowin tools.
- Choose an appropriate license for content you own. Do not apply a license to third-party code without permission.
- Review photos and videos to remove personal information, credentials, Wi-Fi details, serial numbers, and data that cannot be made public.
- Check `git status` and `git diff --cached` before each commit. Do not commit bitstreams, tokens, private keys, log files, or build outputs.
