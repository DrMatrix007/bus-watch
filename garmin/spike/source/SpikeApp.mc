import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class SpikeApp extends Application.AppBase {

    private var mView as SpikeView = new SpikeView();

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        Communications.registerForPhoneAppMessages(mView.method(:onPhoneMessage));
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [mView, new SpikeDelegate(mView)];
    }
}

class SpikeView extends WatchUi.View {

    private const SIZES = [0, 500, 1500];
    private const METHODS = ["msg", "web"];
    private const REPETITIONS = 5;
    private const TIMEOUT_MS = 60000;
    private const GAP_MS = 2000;

    private var mTimer as Timer.Timer = new Timer.Timer();
    private var mNextId as Number = System.getTimer();
    private var mPendingId as Number?;
    private var mSentAt as Number = 0;
    private var mRunning as Boolean = false;
    private var mDone as Number = 0;
    private var mLast as String = "-";
    private var mTimes as Array<Array<Number>> = [];
    private var mFailures as Array<Number> = [0, 0];
    private var mWebError as Number?;
    private var mSummary as Array<String> = ["Press START"];

    function initialize() {
        View.initialize();
    }

    function start() as Void {
        if (mRunning) {
            return;
        }
        mRunning = true;
        mDone = 0;
        mLast = "-";
        mTimes = [];
        for (var i = 0; i < SIZES.size() * METHODS.size(); i++) {
            mTimes.add([] as Array<Number>);
        }
        mFailures = [0, 0];
        mWebError = null;
        sendNext();
    }

    private function total() as Number {
        return REPETITIONS * SIZES.size() * METHODS.size();
    }

    private function sizeIndex() as Number {
        return mDone / METHODS.size() % SIZES.size();
    }

    private function methodIndex() as Number {
        return mDone % METHODS.size();
    }

    function sendNext() as Void {
        var id = mNextId;
        mNextId += 1;
        mPendingId = id;
        var size = SIZES[sizeIndex()];
        mTimer.start(method(:onTimeout), TIMEOUT_MS, false);
        mSentAt = System.getTimer();
        if (methodIndex() == 0) {
            Communications.transmit({"id" => id, "type" => "ping", "size" => size}, null, new SpikeListener(self, id));
        } else {
            Communications.makeWebRequest("http://127.0.0.1:8766/ping?id=" + id + "&size=" + size, null, {
                :method => Communications.HTTP_REQUEST_METHOD_GET,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
                :context => id
            }, method(:onResponse));
        }
        WatchUi.requestUpdate();
    }

    function onPhoneMessage(message as Communications.PhoneAppMessage) as Void {
        var data = message.data;
        if (data instanceof Dictionary && "pong".equals(data["type"])) {
            finish(data["id"] as Number, null);
        }
    }

    function onResponse(code as Number, data as Dictionary or String or Null, id as Object) as Void {
        finish(id as Number, code == 200 ? null : code);
    }

    function onTimeout() as Void {
        finish(mPendingId as Number, "timeout");
    }

    function finish(id as Number, error as Number or String or Null) as Void {
        if (mPendingId == null || id != mPendingId) {
            return;
        }
        var elapsed = System.getTimer() - mSentAt;
        mPendingId = null;
        mTimer.stop();
        if (error == null) {
            mTimes[sizeIndex() * METHODS.size() + methodIndex()].add(elapsed);
            mLast = elapsed + " ms";
        } else {
            mFailures[methodIndex()] += 1;
            if (methodIndex() == 1 && error instanceof Number) {
                mWebError = error;
            }
            mLast = "error " + error;
        }
        System.println(METHODS[methodIndex()] + " " + SIZES[sizeIndex()] + " " + mLast);
        mDone += 1;
        if (mDone < total()) {
            mTimer.start(method(:sendNext), GAP_MS, false);
        } else {
            summarize();
        }
        WatchUi.requestUpdate();
    }

    private function summarize() as Void {
        mRunning = false;
        mSummary = ["median s: msg / web"];
        for (var i = 0; i < SIZES.size(); i++) {
            mSummary.add(SIZES[i] + " B: " + median(mTimes[i * 2]) + " / " + median(mTimes[i * 2 + 1]));
        }
        mSummary.add("fails: " + mFailures[0] + " / " + mFailures[1]);
        if (mWebError != null) {
            mSummary.add("web code: " + mWebError);
        }
        for (var i = 0; i < mSummary.size(); i++) {
            System.println(mSummary[i]);
        }
    }

    private function median(times as Array<Number>) as String {
        var count = times.size();
        if (count == 0) {
            return "-";
        }
        times.sort(null);
        return ((times[(count - 1) / 2] + times[count / 2]) / 2000.0).format("%.2f");
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var lines = mRunning ? [
            mDone + "/" + total(),
            METHODS[methodIndex()] + " " + SIZES[sizeIndex()] + " B",
            "last: " + mLast
        ] : mSummary;
        var lineHeight = dc.getFontHeight(Graphics.FONT_TINY);
        var top = (dc.getHeight() - lineHeight * lines.size()) / 2;
        for (var i = 0; i < lines.size(); i++) {
            dc.drawText(dc.getWidth() / 2, top + i * lineHeight, Graphics.FONT_TINY, lines[i], Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}

class SpikeDelegate extends WatchUi.BehaviorDelegate {

    private var mView as SpikeView;

    function initialize(view as SpikeView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    function onSelect() as Boolean {
        mView.start();
        return true;
    }
}

class SpikeListener extends Communications.ConnectionListener {

    private var mView as SpikeView;
    private var mId as Number;

    function initialize(view as SpikeView, id as Number) {
        ConnectionListener.initialize();
        mView = view;
        mId = id;
    }

    function onError() as Void {
        mView.finish(mId, "transmit");
    }
}
