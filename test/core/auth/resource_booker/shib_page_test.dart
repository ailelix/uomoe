import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/resource_booker/shib_page.dart';

void main() {
  final pageUrl = Uri.parse('https://shib.manchester.ac.uk/idp/profile/SAML2/Redirect/SSO?execution=e1s1');

  test('classifies Shibboleth local storage check page as ShibAutoPost', () {
    const html = '''
<form action="/idp/profile/SAML2/Redirect/SSO?execution=e1s1" method="post">
  <input type="hidden" name="csrf_token" value="tok1"/>
  <input type="hidden" name="shib_idp_ls_exception.shib_idp_session_ss" value=""/>
  <input type="hidden" name="shib_idp_ls_success.shib_idp_session_ss" value="false"/>
  <input type="hidden" name="shib_idp_ls_value.shib_idp_session_ss" value=""/>
  <input type="hidden" name="shib_idp_ls_exception.shib_idp_persistent_ss" value=""/>
  <input type="hidden" name="shib_idp_ls_success.shib_idp_persistent_ss" value="false"/>
  <input type="hidden" name="shib_idp_ls_value.shib_idp_persistent_ss" value=""/>
  <input type="hidden" name="shib_idp_ls_supported" value=""/>
  <input type="submit" name="_eventId_proceed" value="Continue"/>
</form>
''';

    final page = classifyShibPage(pageUrl, html);
    expect(page, isA<ShibAutoPost>());
    final auto = page as ShibAutoPost;
    expect(
      auto.action,
      Uri.parse('https://shib.manchester.ac.uk/idp/profile/SAML2/Redirect/SSO?execution=e1s1'),
    );
    expect(auto.fields['shib_idp_ls_supported'], 'true');
    expect(auto.fields['shib_idp_ls_success.shib_idp_session_ss'], 'true');
    expect(auto.fields['shib_idp_ls_success.shib_idp_persistent_ss'], 'true');
    expect(auto.fields['_eventId_proceed'], '');
    expect(auto.fields['csrf_token'], 'tok1');
  });

  // Shown on every SSO when the IdP session already exists ("Saving Session
  // Information"). Field set captured from the live IdP on 2026-12-01; note it
  // has no shib_idp_ls_supported input.
  test('classifies Shibboleth local storage WRITE page as ShibAutoPost', () {
    const html = '''
<title>Web Login Service</title>
<p>Web Login Service - Saving Session Information...</p>
<form action="/shibboleth-idp/profile/SAML2/Redirect/SSO?execution=e2s1" method="post">
  <input type="hidden" name="csrf_token" value="tok2"/>
  <input type="hidden" name="shib_idp_ls_exception.shib_idp_session_ss" value=""/>
  <input type="hidden" name="shib_idp_ls_success.shib_idp_session_ss" value="false"/>
  <input type="hidden" name="_eventId_proceed" value=""/>
</form>
''';

    final page = classifyShibPage(
      Uri.parse('https://shib.manchester.ac.uk/shibboleth-idp/profile/SAML2/Redirect/SSO?execution=e2s1'),
      html,
    );
    expect(page, isA<ShibAutoPost>());
    final auto = page as ShibAutoPost;
    expect(
      auto.action,
      Uri.parse('https://shib.manchester.ac.uk/shibboleth-idp/profile/SAML2/Redirect/SSO?execution=e2s1'),
    );
    expect(auto.fields['csrf_token'], 'tok2');
    expect(auto.fields['shib_idp_ls_success.shib_idp_session_ss'], 'true');
    expect(auto.fields['shib_idp_ls_exception.shib_idp_session_ss'], '');
    expect(auto.fields['_eventId_proceed'], '');
  });

  test('classifies SAMLResponse auto-submit form as ShibAutoPost', () {
    const html = '''
<form action="https://sciauth-core.scientia.com/Saml2/Acs" method="post">
  <input type="hidden" name="RelayState" value="rs123"/>
  <input type="hidden" name="SAMLResponse" value="PHNhbWw+"/>
</form>
''';

    final page = classifyShibPage(pageUrl, html);
    expect(page, isA<ShibAutoPost>());
    final auto = page as ShibAutoPost;
    expect(auto.action, Uri.parse('https://sciauth-core.scientia.com/Saml2/Acs'));
    expect(auto.fields['RelayState'], 'rs123');
    expect(auto.fields['SAMLResponse'], 'PHNhbWw+');
  });

  test('classifies username/password form as ShibLoginForm with hidden fields', () {
    const html = '''
<form action="/idp/profile/SAML2/Redirect/SSO?execution=e1s2" method="post">
  <input type="hidden" name="csrf_token" value="tok2"/>
  <input type="text" name="j_username"/>
  <input type="password" name="j_password"/>
  <input type="checkbox" name="donotcache" value="1"/>
</form>
''';

    final page = classifyShibPage(pageUrl, html);
    expect(page, isA<ShibLoginForm>());
    final form = page as ShibLoginForm;
    expect(form.hiddenFields['csrf_token'], 'tok2');
    expect(form.hiddenFields.containsKey('j_password'), isFalse);
  });

  test('classifies Stale Request page as ShibStaleRequest', () {
    const html = '<html><body><h1>Web Login Service - Stale Request</h1></body></html>';
    expect(classifyShibPage(pageUrl, html), isA<ShibStaleRequest>());
  });

  test('classifies Duo iframe page as ShibUnknown', () {
    const html = '<html><body><div id="duo_iframe"></div></body></html>';
    expect(classifyShibPage(pageUrl, html), isA<ShibUnknown>());
  });
}
