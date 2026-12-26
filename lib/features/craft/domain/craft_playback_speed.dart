/// Shared playback-speed constants and normalization for Craft card audio.
library;

const double kCraftNormalSpeed = 1.0;
const double kCraftSlowSpeed = 0.85;

bool isCraftSlowSpeed(double speed) => (speed - kCraftSlowSpeed).abs() < 0.01;

double normalizeCraftPlaybackSpeed(double speed) =>
    isCraftSlowSpeed(speed) ? kCraftSlowSpeed : kCraftNormalSpeed;
