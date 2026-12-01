import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.System;

class WorkoutInputDelegate extends WatchUi.InputDelegate {

    private var _view as IntrvlWatchView;
    private var _comm as CommManager;
    private var _lastTapTime as Number = -10000;
    private var _lastTapTop as Boolean = false;
    private const DOUBLE_TAP_MS = 600;

    function initialize(view as IntrvlWatchView, comm as CommManager) {
        InputDelegate.initialize();
        _view = view;
        _comm = comm;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var coords = clickEvent.getCoordinates();
        var y = coords[1];
        var h = 390;

        if (!_view.hasData()) {
            _view.startDemo();   // écran d'attente : un tap lance la démo
            return true;
        }
        if (_view.isDemo()) {
            return true;   // démo : pas de téléphone, on n'envoie rien
        }
        if (_view.isEveryX()) {
            // Every X : DOUBLE tap pour éviter les touches accidentelles.
            // Double tap tout en haut = annuler, ailleurs = étape faite. Un tap seul ne fait rien.
            var now = System.getTimer();
            var top = y < h * 0.2;
            if (now - _lastTapTime <= DOUBLE_TAP_MS && top == _lastTapTop) {
                _lastTapTime = -10000;
                _comm.sendAction(top ? "undo" : "step_done");
            } else {
                _lastTapTime = now;
                _lastTapTop = top;
            }
        } else if (y < h * 0.25) {
            _comm.sendAction("next_block");
        } else {
            _comm.sendAction("pause");
        }
        WatchUi.requestUpdate();
        return true;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER && !_view.isDemo()) {
            _comm.sendAction("pause");
            return true;
        }
        if (keyEvent.getKey() == WatchUi.KEY_ESC) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return true;
        }
        return false;
    }
}