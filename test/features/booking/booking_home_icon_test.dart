import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/features/booking/booking_home_page.dart';

void main() {
  test('maps Scientia SVG icon names to Material icons', () {
    const base = 'https://rbiconsprod.azureedge.net/webcontent/icons/miscellaneous';
    expect(
      bookingTypeIcon('https://s3.amazonaws.com/shared.ws.mirego.com/scientia-resourcebooker/pack1/icn-book.svg'),
      Icons.menu_book_outlined,
    );
    expect(bookingTypeIcon('$base/icn-group-study-space.svg'), Icons.groups_outlined);
    expect(bookingTypeIcon('$base/icn-classroom.svg'), Icons.co_present_outlined);
    expect(bookingTypeIcon('$base/icn-camera.svg'), Icons.videocam_outlined);
    expect(
      bookingTypeIcon('https://s3.amazonaws.com/x/pack1/icn-computer-hardware.svg'),
      Icons.computer_outlined,
    );
  });

  test('unknown or missing icon falls back to a room icon', () {
    expect(bookingTypeIcon(null), Icons.meeting_room_outlined);
    expect(bookingTypeIcon('https://example.com/icn-unknown.svg'), Icons.meeting_room_outlined);
  });
}
