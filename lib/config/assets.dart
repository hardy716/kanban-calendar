/// 번들에 들어가는 자산의 경로.
///
/// compass_app의 `config/assets.dart`와 같은 자리다 — **경로만** 둔다.
/// 데이터 내용은 `data/services/local/`이 읽는다. 경로를 쓰는 곳마다 문자열을
/// 적으면 파일을 옮길 때 어디를 고쳐야 하는지 알 수 없고, 오타는 런타임에만
/// 드러난다.
abstract final class Assets {
  /// 데모 빌드가 처음 보여줄 보드. `pubspec.yaml`의 `assets:`에 등록돼 있다.
  static const demoBoards = 'assets/demo/boards.json';

  /// 데모 빌드가 처음 보여줄 태스크.
  static const demoTasks = 'assets/demo/tasks.json';
}
