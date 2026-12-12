#!/bin/sh
# Phase de build Firebase (déclarée dans Project.swift).
# 1. Copie le GoogleService-Info.plist de la configuration en cours (Debug / AdHoc / Release) dans l'app.
# 2. AdHoc et Release : envoie les dSYM à Crashlytics (pour des crashs lisibles).
# Sans fichier plist pour la configuration : l'app compile sans Firebase (Crashlytics reste inactif).
set -eu

SRC="${SRCROOT}/Config/Firebase/GoogleService-Info-${CONFIGURATION}.plist"
DEST="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/GoogleService-Info.plist"

if [ ! -f "${SRC}" ]; then
  echo "note: ${SRC} absent : build sans Firebase (Crashlytics inactif)."
  rm -f "${DEST}"
  exit 0
fi

cp "${SRC}" "${DEST}"

if [ "${CONFIGURATION}" = "Debug" ]; then
  exit 0
fi

"${BUILD_DIR%/Build/*}/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run"
