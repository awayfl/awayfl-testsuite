package
{
   import flash.display.Sprite;
   import flash.text.TextField;

   /**
    * Typed card container. Fields must be declared: Sprite is sealed,
    * so assigning dynamic properties throws Error #1056 in Flash Player.
    */
   public class Card extends Sprite
   {
      public var face:FrameChild;
      public var label:TextField;
      public var num:TextField;
      public var labelY:Number = 0;
      public var updateAt:int = 0;
      public var applied:Boolean = false;
      public var changeText:Boolean = false;
      public var shiftY:Boolean = false;
      public var changeFrame:Boolean = false;
      public var tint:Boolean = false;
      public var lateFilter:Boolean = false;
   }
}
