// mxpowerd's settings, which own the screen-off time. mxconfig opens a namespace with the schema
// the client was built with: keep this a copy of mxpowerd's schema/org.mechanix.power.toml.
const String powerNamespace = 'org.mechanix.power';

/// The app id mxconfigd checks manifests for (packaging/mxconfig/org.mechanix.settings.toml).
const String settingsAppId = 'org.mechanix.settings';

const String powerSchema =
    'namespace = "org.mechanix.power"\n'
    'version = 1\n'
    'dir = "mechanix/power"\n'
    '\n'
    '[groups.screen]\n'
    'label = "Screen"\n'
    'order = 10\n'
    '\n'
    '[keys.screen.timeout]\n'
    'type = "integer"\n'
    'default = 60\n'
    'min = 10\n'
    'max = 1800\n'
    'label = "Screen timeout"\n'
    'description = "Seconds without input before the screen goes off. It dims a few seconds before (a fifth of the timeout, at most 7 s) and locks 5 s after. Keep awake overrides it."\n'
    '\n'
    '[keys.screen.keep_awake]\n'
    'type = "bool"\n'
    'default = false\n'
    'label = "Keep awake"\n'
    'description = "The user keeps the screen on: it neither dims nor goes off for being idle, and the device doesn\'t sleep for it. Apps may still ask for the same on their own."\n';
