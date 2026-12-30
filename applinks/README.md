# App Links association file

The only thing in this directory is `/.well-known/assetlinks.json`, the file
Android checks before it opens the password-reset link in the app instead of the
browser. It names the shipped package (`com.rafiq.platform`) and the release
certificate's SHA-256.

Deploy it to the project's **default** Hosting site, and nothing else:

```
cd applinks
npx firebase-tools deploy --only hosting --project rafiq-platform-cad61
```

This publishes one file. It does not touch `hosting/` (the account-link page)
and does not touch GitHub Pages. The site root keeps returning 404.
