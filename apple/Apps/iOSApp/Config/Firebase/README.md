# Fichiers Firebase (GoogleService-Info)

Dépose ici un fichier par configuration. Chaque configuration a son bundle ID : enregistre une app iOS par bundle ID dans la console Firebase (Paramètres du projet → Vos applications), puis télécharge son plist :

- `GoogleService-Info-Debug.plist` : bundle ID `app.anotherinterval.ios.debug`
- `GoogleService-Info-AdHoc.plist` : bundle ID `app.anotherinterval.ios.adhoc`
- `GoogleService-Info-Release.plist` : bundle ID `app.anotherinterval.ios`

Ils sont ignorés par git (voir `.gitignore`). Sans fichier pour une configuration, l'app compile sans Firebase.
Le script `Scripts/firebase.sh` copie le bon fichier dans l'app à chaque build. Mode d'emploi : `docs/firebase.md`.
