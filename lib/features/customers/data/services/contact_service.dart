import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';

/// تتعامل مع جهات اتصال الجهاز بطلب الإذن قبل جلب الأسماء والهواتف
/// والبريد الإلكتروني، أو البحث في الأسماء وأرقام الهواتف.
class ContactService {
  /// تطلب من النظام إذناً للوصول إلى جهات الاتصال، وتعيد قيمة
  /// منطقية تبين إن كان النظام قد منح هذا الإذن.
  Future<bool> requestPermission() async {
    final status = await Permission.contacts.request();
    return status.isGranted;
  }

  /// تطلب الإذن أولاً ثم تجلب أسماء جهات الاتصال وأرقام هواتفها
  /// وعناوين بريدها الإلكتروني؛ وتعيد قائمة فارغة إذا لم يُمنح الإذن.
  Future<List<Contact>> getContacts() async {
    if (await requestPermission()) {
      return FlutterContacts.getAll(
        properties: {
          ContactProperty.name,
          ContactProperty.phone,
          ContactProperty.email,
        },
      );
    }
    return [];
  }

  /// تبحث في القائمة المتاحة عن الاسم الكامل دون اعتبار حالة الأحرف،
  /// أو رقم هاتف يحتوي الاستعلام؛ وتعيد الجميع إذا كان الاستعلام فارغاً.
  Future<List<Contact>> searchContacts(String query) async {
    final contacts = await getContacts();
    if (query.isEmpty) return contacts;

    return contacts.where((contact) {
      final firstName = contact.name?.first ?? '';
      final lastName = contact.name?.last ?? '';
      final fullName = '$firstName $lastName'.toLowerCase();
      return fullName.contains(query.toLowerCase()) ||
          contact.phones.any((phone) => phone.number.contains(query));
    }).toList();
  }
}
