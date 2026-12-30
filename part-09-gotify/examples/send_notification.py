# Part 9 — Gotify (send a notification from Python)
# Blog post: https://cslev.vip/blog/raspberry-pi-self-hosting-part-9/
import requests

# Replace with your Gotify server URL and app token
gotify_url = "https://[YOUR_GOTIFY_DOMAIN]/message"
app_token = "[YOUR_APP_TOKEN]"

payload = {
    "title": "Machine learning",
    "message": "Training the new LLM is finally ready",
    "priority": 5
}

response = requests.post(gotify_url, headers={"X-Gotify-Key": app_token}, json=payload)

if response.status_code == 200:
    print("Notification sent successfully!")
else:
    print(f"Failed to send notification: {response.status_code} - {response.text}")
