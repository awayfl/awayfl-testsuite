package
{
   import flash.display.Shape;
   import flash.display.Sprite;

   /**
    * Stand-in for a two-frame colour clip. Both frames are the same
    * 80x70 size so a later gotoAndStop does not change the parent's
    * cache pad. Frame 1 is a grey body with a grey bar; frame 2 keeps
    * the same body and swaps the bar to blue by removing the grey
    * child and adding the blue one (the timeline constructFrame path,
    * not a visibility toggle).
    */
   public class FrameChild extends Sprite
   {
      private var _body:Shape;
      private var _grey:Shape;
      private var _blue:Shape;
      private var _frame:int = 1;

      public function FrameChild()
      {
         _body = new Shape();
         _body.graphics.beginFill(0xc8c8c8);
         _body.graphics.drawRoundRect(0, 18, 80, 52, 10, 10);
         _body.graphics.endFill();
         _body.graphics.beginFill(0xdedede);
         _body.graphics.drawCircle(40, 44, 18);
         _body.graphics.endFill();
         _body.graphics.beginFill(0xb0b0b0);
         _body.graphics.drawCircle(40, 44, 10);
         _body.graphics.endFill();
         addChild(_body);

         _grey = new Shape();
         _grey.graphics.beginFill(0x888888);
         _grey.graphics.drawRect(0, 0, 80, 16);
         _grey.graphics.endFill();

         _blue = new Shape();
         _blue.graphics.beginFill(0x3399ff);
         _blue.graphics.drawRect(0, 0, 80, 16);
         _blue.graphics.endFill();

         addChild(_grey);
      }

      public function gotoAndStop(frame:Object, scene:String = null):void
      {
         _frame = int(frame);
         if (_frame < 2)
         {
            if (contains(_blue))
               removeChild(_blue);
            if (!contains(_grey))
               addChild(_grey);
         }
         else
         {
            if (contains(_grey))
               removeChild(_grey);
            if (!contains(_blue))
               addChild(_blue);
         }
      }

      public function get currentFrame():int
      {
         return _frame;
      }
   }
}
