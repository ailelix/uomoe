import 'dart:ui';

const String _disclaimerEn = '''
uomoe is an independent, unofficial application and is not affiliated with, endorsed by, sponsored by, or maintained by the University of Manchester, Instructure (Canvas LMS) or Scientia (Resource Booker).

This application is developed using the Canvas API, with reference to the official Canvas Android application, and integrates APIs from the University of Manchester portals. All respective trademarks, names, logos, and intellectual property belong to their respective owners.

If you believe that any part of this project infringes upon your intellectual property rights or other legitimate interests, please contact the developer so that appropriate action can be taken.

This application is provided on an "AS IS" and "AS AVAILABLE" basis, without warranties of any kind, express or implied, including but not limited to accuracy, reliability, availability, and fitness for a particular purpose.

To the fullest extent permitted by applicable law, the developer shall not be liable for any loss, damage, missed deadlines, inaccurate information, data loss, or other consequences arising from the use of or inability to use this application.

Users are advised to verify important academic information through official university services. Use of this application is at your own risk.''';

const String _disclaimerZh = '''
uomoe 是一个独立的非官方应用，与曼彻斯特大学、Instructure（Canvas LMS）及 Scientia（Resource Booker）均无隶属关系，也未获得上述机构的认可、赞助或维护。

本应用基于 Canvas API 开发，参考了 Canvas 官方 Android 应用，并接入了曼彻斯特大学各门户网站的接口。相关商标、名称、标志及其他知识产权均归各自所有者所有。

如果你认为本项目的任何部分侵犯了你的知识产权或其他合法权益，请联系开发者，以便及时采取相应措施。

本应用按「现状」和「现有」基础提供，不作任何明示或默示的保证，包括但不限于准确性、可靠性、可用性及对特定用途的适用性。

在适用法律允许的最大范围内，对于因使用或无法使用本应用而导致的任何损失、损害、错过截止日期、信息不准确、数据丢失或其他后果，开发者概不负责。

请通过学校官方渠道核实重要的学业信息。使用本应用的风险由你自行承担。''';

/// Returns the full disclaimer body (spec §10) in Chinese for Chinese locales,
/// or English otherwise.
String disclaimerText(Locale locale) {
  if (locale.languageCode.toLowerCase() == 'zh') {
    return _disclaimerZh;
  }
  return _disclaimerEn;
}
