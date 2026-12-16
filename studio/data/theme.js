// Everything the composition draws with, as data. Edit here, or on the page
// (the page can download an updated copy of this file).
window.STUDIO_THEME = {
  colors: {
    fieldFrom: '#F43F5E',
    fieldMid: '#BE123C',
    fieldTo: '#9F1239',
    fieldMidStop: 0.45,
    glow: '#FFFFFF',
    glowAlpha: 0.14,
    headline: '#FFFFFF',
    wordmark: '#FFFFFF',
    frame: '#9F1239',
    shadow: 'rgba(76,5,25,0.30)',
    shadowBlur: 38,
    shadowDy: 18,
    headlineShadow: 'rgba(0,0,0,0.20)',
  },
  // fractions of the canvas width (or height where the name says so), so one
  // composition serves every preset
  geometry: {
    padX: 0.056,
    lockupTop: 0.043,
    markHeight: 0.0323,
    wordSize: 0.0279,
    lockupGap: 0.0106,
    headlineTop: 0.088,
    headlineHeight: 0.133,
    headlineSizeEn: 0.0290,
    headlineSizeAr: 0.0311,
    headlineLineHeight: 1.3,
    headlineTrackingEn: -0.4,
    headlineTrackingAr: 0,
    phoneTop: 0.223,
    phoneScale: 0.86,
    corner: 0.079,
  },
  glow: { centerY: 0.35, radius: 0.95 },
  // The feature graphic is one image, not a set: Play wants brand and promise
  // there, and warns against device imagery in that slot.
  feature: {
    en: 'Restaurants and groceries\nin El Arish, delivered.',
    ar: 'مطاعم وبقالة العريش\nتوصيل لحد باب البيت',
  },
  // pixel size and the screen set each store's slot needs. A preset's aspect
  // must match its screen set's aspect: the app's layout depends on the device
  // width, so one device's screen cannot stand in for another's.
  presets: [
    { id: 'iphone', label: 'App Store iPhone (large Dynamic Island)', w: 1290, h: 2796, screenSet: 'phone', screenW: 430, screenH: 932 },
    { id: 'ipad', label: 'App Store iPad 13-inch', w: 2064, h: 2752, screenSet: 'tablet', screenW: 1032, screenH: 1376 },
    { id: 'play', label: 'Play phone 9:16', w: 1080, h: 1920, screenSet: 'android', screenW: 360, screenH: 640 },
    { id: 'feature', label: 'Play feature graphic 1024x500', w: 1024, h: 500, screenSet: null, screenW: 1024, screenH: 500 },
  ],
};
