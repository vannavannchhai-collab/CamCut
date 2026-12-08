import os
import base64
import json
import urllib.request
import urllib.error

USERNAME = "vannavannchhai-collab"
REPO = "CamCut"
TOKEN = input("បញ្ចូល GitHub Token (ghp_...): ").strip()

headers = {
    "Authorization": f"token {TOKEN}",
    "Accept": "application/vnd.github.v3+json",
    "Content-Type": "application/json",
    "User-Agent": "CamCut-Builder"
}

# 1. ប្តូរ Repo ទៅជា Public ដើម្បីប្រើ GitHub Actions Free គ្មានដែនកំណត់
try:
    repo_req = urllib.request.Request(
        f"https://api.github.com/repos/{USERNAME}/{REPO}",
        data=json.dumps({"private": False}).encode("utf-8"),
        headers=headers,
        method="PATCH"
    )
    urllib.request.urlopen(repo_req)
    print("🔓 បានប្តូរ CamCut ទៅជា Public ដើម្បីប្រើ GitHub Actions Free!")
except Exception as e:
    print(f"ℹ️ ចំណាំ Repo: {e}")

# 2. Upload គ្រប់ File ទាំងអស់ឡើងវិញ
for root, dirs, files in os.walk("."):
    if ".git" in dirs:
        dirs.remove(".git")
    for file in files:
        if file in ["push_github.py", "force_build.py", "add_camcut_icon.py", "fix_responsive_ui.py", "upgrade_camcut_full.py", ".DS_Store"]:
            continue
        
        local_path = os.path.join(root, file)
        github_path = os.path.relpath(local_path, ".").replace("\\", "/")
        
        with open(local_path, "rb") as f:
            content_b64 = base64.b64encode(f.read()).decode("utf-8")
            
        api_url = f"https://api.github.com/repos/{USERNAME}/{REPO}/contents/{github_path}"
        
        sha = None
        try:
            get_req = urllib.request.Request(api_url, headers=headers)
            with urllib.request.urlopen(get_req) as resp:
                sha = json.loads(resp.read().decode()).get("sha")
        except urllib.error.HTTPError:
            pass
            
        payload = {
            "message": f"Update V2.0: {github_path}",
            "content": content_b64,
            "branch": "main"
        }
        if sha:
            payload["sha"] = sha
            
        try:
            put_req = urllib.request.Request(
                api_url,
                data=json.dumps(payload).encode("utf-8"),
                headers=headers,
                method="PUT"
            )
            urllib.request.urlopen(put_req)
            print(f"✅ Upload ជោគជ័យ៖ {github_path}")
        except urllib.error.HTTPError as e:
            print(f"❌ បរាជ័យលើ {github_path}: {e.read().decode()}")

# 3. បញ្ជាឱ្យ GitHub Actions Workflow ដំណើរការភ្លាមៗ (Workflow Dispatch)
try:
    dispatch_url = f"https://api.github.com/repos/{USERNAME}/{REPO}/actions/workflows/build-ipa.yml/dispatches"
    disp_req = urllib.request.Request(
        dispatch_url,
        data=json.dumps({"ref": "main"}).encode("utf-8"),
        headers=headers,
        method="POST"
    )
    urllib.request.urlopen(disp_req)
    print("🚀 បានបញ្ជាឱ្យ GitHub Actions ចាប់ផ្តើម Build .ipa ភ្លាមៗហើយ!")
except urllib.error.HTTPError as e:
    print(f"⚠️ មិនអាច Trigger ដោយស្វ័យប្រវត្តិ (សូមចុច Run workflow លើ Safari): {e.read().decode()}")

print("\n👉 ចូលមើលនៅ៖ https://github.com/vannavannchhai-collab/CamCut/actions")
