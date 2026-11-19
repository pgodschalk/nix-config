_: {
  # The one local setting declared: the date format and which calendars
  # are shown belong to the Amie account, the Apple Calendar connection
  # is a macOS permission, and the pill's display and mute shortcut are
  # left to the app.
  #
  # "Hide notch for others" keeps its notch pill out of screen sharing
  # and recordings.
  targets.darwin.defaults."so.amie.electron-app-setapp".hideNotchFromCapture = true;
}
