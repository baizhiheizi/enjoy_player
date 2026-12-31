import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';

/// Stub [RecordingInputDeviceCtrl] avoiding microphone enumeration in tests.
class FakeRecordingInputDeviceCtrl extends RecordingInputDeviceCtrl {
  FakeRecordingInputDeviceCtrl({
    this.initial = const RecordingInputDeviceState(
      devices: [],
      selectedId: null,
      persistedId: null,
    ),
  });

  final RecordingInputDeviceState initial;

  @override
  Future<RecordingInputDeviceState> build() async => initial;

  @override
  Future<void> refresh() async {}
}
