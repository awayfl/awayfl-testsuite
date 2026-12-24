package {
    import flash.display.Sprite;
    import flash.events.Event;

    // ComboBox redispatches the list's SELECT event (SimpleGUI in Advanced_MultiPassSponzaDemo).
    public class Stage3DEventRedispatchTest extends Sprite {
        private var b:Sprite = new Sprite();
        private var nm:Object = {};

        public function Stage3DEventRedispatchTest() {
            nm[b] = "B";
            nm[this] = "A";
            addChild(b);
            b.addEventListener("foo", onB);
            addEventListener("foo", onA);
            var e:Event = new Event("foo");
            trace("fresh target=" + who(e.target));
            b.dispatchEvent(e);
            trace("after target=" + who(e.target));
            dispatchEvent(e);
            trace("redispatched target=" + who(e.target));
            trace("DONE");
        }

        private function who(o:Object):String {
            return o == null ? "null" : (nm[o] || "other");
        }

        private function onB(e:Event):void {
            trace("onB target=" + who(e.target) + " current=" + who(e.currentTarget));
            // redispatch while the original dispatch is still running
            dispatchEvent(e);
        }

        private function onA(e:Event):void {
            trace("onA target=" + who(e.target) + " current=" + who(e.currentTarget));
        }
    }
}
