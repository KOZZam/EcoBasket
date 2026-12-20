import 'install_device.dart';

/// Outside the web version there is nothing to install.
InstallDevice browserInstallDevice() => _NoInstall();

class _NoInstall implements InstallDevice {
  @override
  InstallWay get way => InstallWay.none;
  @override
  bool get installed => false;
  @override
  bool get canPrompt => false;
  @override
  Future<bool> prompt() async => false;
  @override
  void listen(void Function() listener) {}
}
