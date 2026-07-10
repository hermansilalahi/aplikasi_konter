class ResponsiveHelper {
  static const double mobileMaxWidth = 600;
  static const double tabletMaxWidth = 900;
  static const double desktopMaxWidth = 1000;

  static bool isMobile(double width) => width < mobileMaxWidth;

  static bool isTablet(double width) =>
      width >= mobileMaxWidth && width < tabletMaxWidth;

  static bool isDesktop(double width) => width >= tabletMaxWidth;

  static double getMaxContentWidth(double screenWidth) {
    if (isDesktop(screenWidth)) return desktopMaxWidth;
    if (isTablet(screenWidth)) return 800;
    return double.infinity;
  }

  static int getGridColumns(double screenWidth) {
    if (isDesktop(screenWidth)) return 4;
    if (isTablet(screenWidth)) return 3;
    return 2;
  }

  static double getResponsivePadding(double screenWidth) {
    if (isDesktop(screenWidth)) return 32;
    if (isTablet(screenWidth)) return 24;
    return 16;
  }

  static double getResponsiveFontSize(
    double screenWidth, {
    required double mobileSize,
    required double tabletSize,
    required double desktopSize,
  }) {
    if (isDesktop(screenWidth)) return desktopSize;
    if (isTablet(screenWidth)) return tabletSize;
    return mobileSize;
  }
}
