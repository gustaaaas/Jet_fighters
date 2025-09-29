module Lib1
    ( examples
    ,Command(..)
    ,Dumpable(..)
    ,Hangar(..)
    ) where

data Dumpable = Examples
  deriving Show

-- This is a "root" ADT representing your grammar,
-- Please expand this ADT as needed
data Command = Dump Dumpable
  | Inspect Hangar
  | Add Hangar
  | Remove Hangar
  | Move Hangar Hangar 
 deriving Show

data Hangar
  =Jet String
  |Prop String
  |SubHangar [Hangar]
  deriving Show


examples :: [Command]
examples = [Dump Examples
    , Inspect (Jet "F-16")
    , Add (SubHangar [Jet "MiG-29", Prop "C-130"])
    , Remove (Jet "F-16")
    , Move (Jet "MiG-29") (SubHangar [Jet "F-16", Prop "C-130"])
    ]
