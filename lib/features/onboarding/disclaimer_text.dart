import 'dart:ui';

const String _disclaimerEn = '''
uomoe is an unofficial, student-made app. It is not affiliated with, endorsed by or supported by The University of Manchester, Instructure (Canvas) or Scientia (Resource Booker).

You always sign in on the official university and Canvas sign-in pages. uomoe never sees your password. Your data stays on your device and is exchanged only with university and Canvas servers; uomoe has no server of its own.

To sign in to Canvas, uomoe identifies itself as the official Canvas mobile app. Canvas or the university may stop this at any time, and uomoe may then stop working.

uomoe is provided "as is", without warranty of any kind. Information shown may be delayed or incomplete. For anything important, such as deadlines, submissions and grades, check the official Canvas website. You use uomoe at your own risk.''';

const String _disclaimerZh = '''
uomoe 是一个由学生制作的非官方 App，与曼彻斯特大学、Instructure（Canvas）、Scientia（Resource Booker）均无隶属、认可或支持关系。

你始终在学校和 Canvas 的官方登录页面登录，uomoe 不会接触到你的密码。你的数据只保存在你的设备上，并且只与学校和 Canvas 的服务器通信；uomoe 没有自己的服务器。

为了登录 Canvas，uomoe 会以 Canvas 官方移动 App 的身份进行连接。Canvas 或学校可能随时阻止这种方式，届时 uomoe 可能无法使用。

uomoe 按「现状」提供，不作任何保证。显示的信息可能有延迟或不完整。截止日期、作业提交、成绩等重要事项，请以 Canvas 官方网站为准。使用 uomoe 的风险由你自行承担。''';

/// Returns the full disclaimer body (spec §10) in Chinese for Chinese locales,
/// or English otherwise.
String disclaimerText(Locale locale) {
  if (locale.languageCode.toLowerCase() == 'zh') {
    return _disclaimerZh;
  }
  return _disclaimerEn;
}
