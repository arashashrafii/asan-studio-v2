# Dashboard smoke test for maintainers

Allow 10–15 minutes. Use the Android or iOS app, or the Web dashboard at `http://localhost:3000`.

## Before starting

- Record your device, operating system or browser, app version, and start time.
- Use non-sensitive images and test content. Keep the test local and avoid overwriting a live site.
- Export a backup or ZIP of the current state and confirm that the file was saved.

## Steps

1. Create a test item or project named **Dashboard Test 1** with the description **This content is for testing only**. Add a short text section and confirm it was created.
2. Add three images with alt text. Reorder them, save, and verify the images, alt text, and order.
3. Close and reopen the app or page. Confirm the title, text, images, and order persisted.
4. Open the preview from the dashboard. If needed, enable the test item's visibility and save. Check its title, text, image order, and detail page.
5. Edit a sentence, save, and reopen the preview. Confirm the updated text appears.
6. Export the static site as a ZIP. Check for `index.html` and the test item route inside the archive. Open the publishing section and identify which controls publish externally and which produce local output.

## Report

For each step, record **Passed**, **Uncertain**, or **Blocked**, with a short explanation. Note the most significant problem and a suggested change. For each problem, say what you tried, what you clicked, what you expected, and what happened.
