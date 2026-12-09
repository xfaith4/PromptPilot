# Prompt Pilot first-run checklist

Thank you for trying Prompt Pilot. This checklist takes about 20 to 30 minutes. Work
through it in order and write down what happens at each step, especially anything
that confused you, took longer than expected, or did not match these instructions.
Failures are the most useful thing you can report.

You need a Windows 10 or 11 PC and an API key from OpenAI, Anthropic or GitHub
Models. An API account is separate from a ChatGPT or Claude chat subscription. The
whole checklist should cost well under one US dollar in API credits.

## 1. Get the app

1. Open the release page you were given and download the ZIP and its `.sha256` file.
2. Check the download. In PowerShell, in the folder holding the ZIP:

   ```powershell
   Get-FileHash .\Prompt_Pilot-*.zip -Algorithm SHA256
   ```

   Compare the result with the hash in the `.sha256` file. Note whether they match.
3. Extract the ZIP to a folder of your choice. If you can, pick a folder whose path
   contains a space, for example `Documents\Prompt Pilot test`.

## 2. First launch

1. Double-click **Start Prompt Pilot.cmd**.
2. Release candidates are not code-signed, so Windows may show "Windows protected
   your PC". If it does, choose **More info > Run anyway** and note that it appeared.
3. Note how long the window took to appear and whether anything looked broken,
   cut off, or hard to read.

## 3. Add a key

1. Open **Settings > Providers and API keys**.
2. Choose your provider and a model, enter your key, and pick encrypted storage or
   session-only use.
3. Click **Test a short request**. Note whether it succeeded and, if not, the exact
   message.

## 4. Refine a prompt

1. Write a real request you would normally give an AI assistant: something from your
   own work or life, a few sentences long.
2. Leave the profile at its default or choose one that fits. Set the run budget to
   **$0.25**.
3. Click **Refine prompt**. While it runs, check that the window still responds.
4. Read the refined draft. Use **Compare** to see what changed from your original.
5. Choose **Use prompt to answer** and read the answer.

## 5. Optional extras

Do any of these that are easy for you:

- Attach a text file or an Excel workbook under the reference-file option, check
  **Include the selected file's text**, and read the preview before sending.
- Click **Cancel** during a refine and confirm it stops.
- Close the app, start it again, and check that your session came back.
- Try the app at a different display scaling (125%, 150% or 200%) or a small window.
- Run it under a Windows account that is not an administrator.

## 6. Report back

Copy this template into a message or file and fill it in. Do not include your API
key. Leave out the prompt text if it is private; a one-line description is enough.

```text
Windows version and edition:
Display scaling:
Admin account (yes/no):
Folder path had a space (yes/no):
Hash matched (yes/no):
SmartScreen warning shown (yes/no):
Provider and model:
Short-request test result:

Step where you first got stuck or confused, if any:
Error messages, word for word:

Was the refined prompt better than your original? Why or why not:
Was the answer to the refined prompt better than you would have expected otherwise:
Would you use this again for real work (yes/no/maybe), and for what:
Anything else:
```

If something failed, the app writes logs to the `logs` folder beside
**Start Prompt Pilot.cmd**, or to `%AppData%\Prompt Pilot\logs` if that folder
cannot be written. Keys are redacted, but read a log before sharing it and
send only the lines around the failure.
