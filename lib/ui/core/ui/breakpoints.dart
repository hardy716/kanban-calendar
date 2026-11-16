/// 모바일 레이아웃과 데스크톱 레이아웃을 가르는 폭(논리 픽셀).
///
/// 웹과 데스크톱에서는 창 크기가 런타임에 바뀌므로, 이 값으로 분기하는 코드는
/// 반드시 build 안에서 MediaQuery.sizeOf 또는 LayoutBuilder로 폭을 읽어야 한다.
/// initState에 캐시하면 리사이즈에 반응하지 않는다.
const double kMobileBreakpoint = 600.0;
