
import 'package:stashcc/stashcc.dart' as stash;

Future<void> main() async {
  final result = await stash.upload('photo.jpg', expiry: '1d');
  print(result['url']);
}
