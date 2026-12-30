import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class HelloGarminView extends WatchUi.View {
    var _screenDots;
    var _screenIndex;
    var _store;
    var _fmt;
    var _animTick = 0;
    var _onboardingDelayStarted;
    var _manualHelperDelayStarted;
    var _onboardingTimer;
    // Last tapped circle for brief fill flash: 1=L, 2=R, 3=B (matches FeedingTouchLayout); null = none.
    var _flashCircleCode = null;
    var _flashFramesRemaining = 0;

    function initialize() {
        View.initialize();
        _screenIndex = 1;
        _screenDots = new ScreenIndicator();
        _store = new FeedingStore();
        _fmt = new FeedingFormatters();
        _onboardingDelayStarted = false;
        _manualHelperDelayStarted = false;
        _onboardingTimer = null;
    }

    function onLayout(dc) {
    }

    function onShow() {
        WatchUi.animate(self, :_animTick, WatchUi.ANIM_TYPE_LINEAR, 0, 1, 3600.0, null);

        if ((new OnboardingHintStore()).isManualAddHelperPending()) {
            if (!_manualHelperDelayStarted) {
                _manualHelperDelayStarted = true;
                _onboardingTimer = new Timer.Timer();
                _onboardingTimer.start(self.method(:manualHelperDeferredPush), 100, false);
            }
            return;
        }

        if (_onboardingDelayStarted) {
            return;
        }
        if ((new OnboardingHintStore()).isMenuHelperSeen()) {
            _onboardingDelayStarted = true;
            return;
        }
        _onboardingDelayStarted = true;
        _onboardingTimer = new Timer.Timer();
        _onboardingTimer.start(self.method(:onboardingDeferredPush), 1000, false);
    }

    // Timer callback must be an instance method; self.method yields Method() as Void for Timer.start.
    function onboardingDeferredPush() as Void {
        if ((new OnboardingHintStore()).isMenuHelperSeen()) {
            return;
        }
        WatchUi.pushView(new OnboardingOverlayView(:menu, _screenIndex), new OnboardingOverlayDelegate(_screenIndex, :menu), WatchUi.SLIDE_IMMEDIATE);
    }

    function manualHelperDeferredPush() as Void {
        if (!(new OnboardingHintStore()).isManualAddHelperPending()) {
            return;
        }
        WatchUi.pushView(new OnboardingOverlayView(:manualAdd, _screenIndex), new OnboardingOverlayDelegate(_screenIndex, :manualAdd), WatchUi.SLIDE_IMMEDIATE);
    }

    function onHide() {
        WatchUi.cancelAllAnimations();
    }

    // Circle flash state (optional). Not invoked from current FeedingActions paths; kept for layout/animation hooks.
    function noteCircleFlash(circleCode) {
        _flashCircleCode = circleCode;
        _flashFramesRemaining = 6;
    }

    function onUpdate(dc) {
        var screenWidth = dc.getWidth();
        var screenHeight = dc.getHeight();
        var centerX = screenWidth / 2;
        var centerY = screenHeight / 2;
        var circleRadius = (screenWidth < screenHeight ? screenWidth : screenHeight) / 2;
        var entries = _store.loadRecentFeedings();
        var entryList = entries as Array;

        // High-contrast base.
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, 0, screenWidth, screenHeight);
        dc.fillCircle(centerX, centerY, circleRadius);

        var nowTs = Time.now().value();
        var mainHP = _mainRowHighlightParts(nowTs, entries) as Array;
        var mainText = mainHP[0] + mainHP[1];
        var lowerTexts = _buildLowerRowTexts(entries) as Array;

        var highlightRowY = screenHeight * 58 / 100;
        var maxMainWidth = screenWidth * 94 / 100;
        var mainCenterX = screenWidth / 2 + screenWidth * 2 / 100;

        var highlightFont;
        if (entryList.size() == 0) {
            highlightFont = _pickFittingFont(dc, mainText, [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY], maxMainWidth);
        } else {
            highlightFont = _pickMainRowFont(dc, nowTs, entryList, maxMainWidth);
        }

        if (_flashCircleCode != null) {
            _flashFramesRemaining -= 1;
            if (_flashFramesRemaining <= 0) {
                _flashCircleCode = null;
            }
        }

        _drawTime(dc, screenWidth, screenHeight);
        _drawTopCircles(dc, screenWidth, screenHeight);
        _drawDivider(dc, screenWidth, screenHeight);
        _drawMiddleHighlightedRow(dc, mainCenterX, highlightRowY, highlightFont, mainHP[0], mainHP[1], mainHP[2]);
        _drawSecondDivider(dc, screenWidth, screenHeight);
        _drawLowerRows(dc, screenWidth, screenHeight, lowerTexts[0], lowerTexts[1]);

        _screenDots.draw(dc, screenWidth, screenHeight, _screenIndex, highlightRowY);
    }

    function _drawTopCircles(dc, screenWidth, screenHeight) {
        var rowY = screenHeight * 31 / 100;
        var circleRadius = screenWidth * 12 / 100;
        var settings = new AppSettingsStore();
        if (!settings.showFeedingSides()) {
            var breastX = screenWidth * 35 / 100;
            var newBottleX = screenWidth * 65 / 100;
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_BLACK);
            if (settings.isFeedingEnabled(9)) {
                dc.fillCircle(breastX, rowY, circleRadius);
            }
            if (settings.isFeedingEnabled(3)) {
                dc.fillCircle(newBottleX, rowY, circleRadius);
            }
            if (settings.isFeedingEnabled(9)) {
                dc.setColor(Graphics.COLOR_DK_GREEN, Graphics.COLOR_LT_GRAY);
                dc.drawText(breastX, rowY, Graphics.FONT_SMALL, "Br", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            if (settings.isFeedingEnabled(3)) {
                dc.setColor(Graphics.COLOR_DK_BLUE, Graphics.COLOR_LT_GRAY);
                dc.drawText(newBottleX, rowY, Graphics.FONT_SMALL, "Bo", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            return;
        }
        var leftX = screenWidth * 24 / 100;
        var bottleX = screenWidth * 50 / 100;
        var rightX = screenWidth * 76 / 100;

        var fillL = _flashCircleCode == 1 ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY;
        var fillB = _flashCircleCode == 3 ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY;
        var fillR = _flashCircleCode == 2 ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY;

        if (settings.isFeedingEnabled(1)) {
            dc.setColor(fillL, Graphics.COLOR_BLACK);
            dc.fillCircle(leftX, rowY, circleRadius);
            dc.setColor(Graphics.COLOR_DK_GREEN, fillL);
            dc.drawText(leftX, rowY, Graphics.FONT_MEDIUM, "L", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (settings.isFeedingEnabled(3)) {
            dc.setColor(fillB, Graphics.COLOR_BLACK);
            dc.fillCircle(bottleX, rowY, circleRadius);
            dc.setColor(Graphics.COLOR_DK_BLUE, fillB);
            dc.drawText(bottleX, rowY, Graphics.FONT_MEDIUM, "B", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (settings.isFeedingEnabled(2)) {
            dc.setColor(fillR, Graphics.COLOR_BLACK);
            dc.fillCircle(rightX, rowY, circleRadius);
            dc.setColor(Graphics.COLOR_DK_GREEN, fillR);
            dc.drawText(rightX, rowY, Graphics.FONT_MEDIUM, "R", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function _drawTime(dc, screenWidth, screenHeight) {
        (new MainScreenTimeDisplay()).draw(dc, screenWidth, screenHeight);
    }

    function _drawDivider(dc, screenWidth, screenHeight) {
        var y = screenHeight * 47 / 100;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawLine(0, y, screenWidth, y);
    }

    // baseText + timerSuffix on one line; timerSuffix blinks white / light gray by wall-clock second.
    function _drawMiddleHighlightedRow(dc, centerX, highlightRowY, font, baseText, timerSuffix, timerUseWhite) {
        if (timerSuffix.length() == 0) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            dc.drawText(
                centerX,
                highlightRowY,
                font,
                baseText,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
            return;
        }

        var baseW = dc.getTextWidthInPixels(baseText, font);
        var suffixW = dc.getTextWidthInPixels(timerSuffix, font);
        var totalW = baseW + suffixW;
        var startX = centerX - totalW / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawText(
            startX,
            highlightRowY,
            font,
            baseText,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );

        if (timerUseWhite) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        } else {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_BLACK);
        }
        dc.drawText(
            startX + baseW,
            highlightRowY,
            font,
            timerSuffix,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    function _drawSecondDivider(dc, screenWidth, screenHeight) {
        var y = screenHeight * 68 / 100;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawLine(0, y, screenWidth, y);
    }

    function _drawLowerRows(dc, screenWidth, screenHeight, firstText, secondText) {
        // Slightly wider measure + small right nudge: longer labels ("Right", "Bottle") keep FONT_SMALL closer to "Left".
        var maxTextWidth = screenWidth * 91 / 100;
        var lowerCenterX = screenWidth / 2 + screenWidth * 3 / 100;

        var firstFont = _pickFittingFont(dc, firstText, [Graphics.FONT_SMALL, Graphics.FONT_XTINY], maxTextWidth);
        var secondFont = _pickFittingFont(dc, secondText, [Graphics.FONT_SMALL, Graphics.FONT_XTINY], maxTextWidth);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawText(
            lowerCenterX,
            screenHeight * 79 / 100,
            firstFont,
            firstText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.drawText(
            lowerCenterX,
            screenHeight * 90 / 100,
            secondFont,
            secondText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    function _pickFittingFont(dc, text, fonts, maxWidth) {
        var fa = fonts as Array;
        for (var i = 0; i < fa.size(); i += 1) {
            var candidate = fa[i];
            if (dc.getTextWidthInPixels(text, candidate) <= maxWidth) {
                return candidate;
            }
        }

        // Fall back to smallest provided candidate if all are too wide.
        return fa[fa.size() - 1];
    }

    // One font for the main row: must fit Left, Right, and Bottle for same time/timer (matches formatter labels).
    function _pickMainRowFont(dc, nowTs, entries, maxWidth) {
        var ent = entries as Array;
        var latest = ent[ent.size() - 1];
        var latestTs = _fmt.entryTs(latest);
        var hhmm = _formatMainRowTimeFromTs(latestTs);
        var elapsed = _fmt.elapsedWholeMinutes(nowTs, latestTs);

        var probeLeft;
        var probeRight;
        var probeBottle;
        if (elapsed <= 60) {
            var suf = " - " + elapsed.toString() + "m";
            probeLeft = hhmm + " - Left" + suf;
            probeRight = hhmm + " - Right" + suf;
            probeBottle = hhmm + " - Bottle" + suf;
        } else {
            probeLeft = hhmm + " - Left";
            probeRight = hhmm + " - Right";
            probeBottle = hhmm + " - Bottle";
        }

        var fonts = [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array;
        var i;
        for (i = 0; i < fonts.size(); i += 1) {
            var candidate = fonts[i];
            var wL = dc.getTextWidthInPixels(probeLeft, candidate);
            var wR = dc.getTextWidthInPixels(probeRight, candidate);
            var wB = dc.getTextWidthInPixels(probeBottle, candidate);
            var wMax = wL;
            if (wR > wMax) {
                wMax = wR;
            }
            if (wB > wMax) {
                wMax = wB;
            }
            if (wMax <= maxWidth) {
                return candidate;
            }
        }

        return Graphics.FONT_XTINY;
    }

    // Main highlighted row should respect 12h/24h setting, but without AM/PM suffix.
    function _formatMainRowTimeFromTs(ts) {
        if (ts == null) {
            return "??:??";
        }
        if (System.getDeviceSettings().is24Hour) {
            return _fmt.formatHmFromTs(ts);
        }

        var moment = new Time.Moment(ts);
        var info = Time.Gregorian.info(moment, Time.FORMAT_SHORT);
        var h24 = info.hour;
        var mm = (info.min < 10 ? "0" : "") + info.min.toString();
        var h12;
        if (h24 == 0) {
            h12 = 12;
        } else if (h24 > 12) {
            h12 = h24 - 12;
        } else {
            h12 = h24;
        }
        return h12.toString() + ":" + mm;
    }

    // [0]=baseText ("HH:MM - Label" or empty-state line), [1]=timerSuffix (" - Xm" or ""),
    // [2]=timerUseWhite (even unix second => white suffix; odd => light gray); only meaningful if [1] non-empty.
    function _mainRowHighlightParts(nowTs, entries) {
        var sec = Time.now().value();
        var timerUseWhite = (sec % 2) == 0;

        if (entries == null) {
            return ["No feedings yet", "", timerUseWhite];
        }

        var ent = entries as Array;
        if (ent.size() == 0) {
            return ["No feedings yet", "", timerUseWhite];
        }

        var latest = ent[ent.size() - 1];
        var latestTs = _fmt.entryTs(latest);
        var baseLabel = _fmt.typeLabel(_fmt.entryType(latest));
        var hhmm = _formatMainRowTimeFromTs(latestTs);
        var baseText = hhmm + " - " + baseLabel;

        var timerSuffix = "";
        var elapsed = _fmt.elapsedWholeMinutes(nowTs, latestTs);
        if (elapsed <= 60) {
            timerSuffix = " - " + elapsed.toString() + "m";
        }

        return [baseText, timerSuffix, timerUseWhite];
    }

    function _buildMainRowText(nowTs, entries) {
        var p = _mainRowHighlightParts(nowTs, entries) as Array;
        return p[0] + p[1];
    }

    function _buildLowerRowTexts(entries) {
        var texts = ["", ""] as Array;

        if (entries == null) {
            texts[0] = "Recent History";
            return texts;
        }

        var ent = entries as Array;
        if (ent.size() == 0) {
            texts[0] = "Recent History";
            return texts;
        }

        var count = ent.size();
        if (count >= 2) {
            var e0 = ent[count - 2];
            var ts0 = _fmt.entryTs(e0);
            var t0 = _fmt.typeLabel(_fmt.entryType(e0));
            texts[0] = _formatMainRowTimeFromTs(ts0) + " - " + t0;
        }
        if (count >= 3) {
            var e1 = ent[count - 3];
            var ts1 = _fmt.entryTs(e1);
            var t1 = _fmt.typeLabel(_fmt.entryType(e1));
            texts[1] = _formatMainRowTimeFromTs(ts1) + " - " + t1;
        }

        return texts;
    }
}
