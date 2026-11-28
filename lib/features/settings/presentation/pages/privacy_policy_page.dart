import 'package:flutter/material.dart';

/// On-device privacy policy. App Store Review guideline 5.1.1 requires
/// the policy to be reachable inside the app.
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(height: 1.7);
    final headingStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.bold,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('سياسة الخصوصية'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('آخر تحديث: 28 نوفمبر 2026', style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          Text(
            'رفيقي تطبيق لمواقيت الصلاة والأذان والقرآن والأذكار والحديث. لا ننشئ حساباً، ولا نبيع بيانات، ولا نستخدم تتبعاً إعلانياً.',
            style: bodyStyle,
          ),
          const SizedBox(height: 20),
          Text('ما الذي يبقى على جهازك', style: headingStyle),
          const SizedBox(height: 8),
          Text(
            'الموقع التقريبي يُستخدم فقط لحساب مواقيت الصلاة على الجهاز، ولا يُرسل إلى خادم خاص بنا.\n\n'
            'الاسم واللقب وصورة الملف الشخصي وإعدادات التنبيه وسجل الحسنات تُحفظ محلياً داخل التطبيق. يمكنك حذف الصورة من الإعدادات.\n\n'
            'تنبيهات الأذان تُجدول على الجهاز نفسه.',
            style: bodyStyle,
          ),
          const SizedBox(height: 20),
          Text('الاتصال بالإنترنت', style: headingStyle),
          const SizedBox(height: 8),
          Text(
            'التلاوة وإذاعة القرآن والتفسير والأحاديث تُجلب من مصادر عامة. هذه الطلبات لا تتضمن اسمك ولا صورتك ولا موقعك.',
            style: bodyStyle,
          ),
          const SizedBox(height: 20),
          Text('الحذف', style: headingStyle),
          const SizedBox(height: 8),
          Text(
            'حذف التطبيق يزيل البيانات المحفوظة على الجهاز. لا توجد نسخة من بياناتك على خادم خاص بالتطبيق لنطلب حذفها.',
            style: bodyStyle,
          ),
          const SizedBox(height: 24),
          Text(
            'Rafeeqi keeps location, profile photo, and preferences on the device. There is no account and no advertising tracker. Network requests load public Quran, tafsir, and hadith content and do not include your name, photo, or location.',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
          ),
        ],
      ),
    );
  }
}
