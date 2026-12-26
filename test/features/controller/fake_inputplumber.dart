import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/controller/data/services/inputplumber_service.dart';

/// An InputPlumber composite device that records the targets it is given.
class FakeComposite extends DBusObject {
  FakeComposite(String name)
    : super(DBusObjectPath('${InputPlumberService.rootPath}/$name'));

  final sets = <List<String>>[];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface == InputPlumberService.compositeIface &&
        call.name == 'SetTargetDevices') {
      sets.add(call.values.first.asStringArray().toList());
      return DBusMethodSuccessResponse();
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}
