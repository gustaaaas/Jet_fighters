module Lib1
    ( examples
    ,Command(..)
    ,Dumpable(..)
    ,Formation(..)
    ) where

data Dumpable = Examples
  deriving Show

-- Formation represents how jets can be combined
data Formation 
  = SingleJet String           -- Single jet (like F-16)
  | Wing String               -- Basic wing formation
  | Merge Formation Formation -- Merge two formations (recursive)
  deriving Show

-- Commands now work with formations instead of hangars
data Command 
  = Dump Dumpable
  | CreateFormation String String Int    -- Name, type, number of aircraft
  | InspectFormation Formation
  | MergeFormations Formation Formation String -- Merge formations into new one
  | ShuffleFormation String
  deriving Show

examples :: [Command]
examples = 
    [ Dump Examples
    , CreateFormation "Alpha Wing" "F-16" 4
    , InspectFormation (SingleJet "MiG-29")
    , MergeFormations 
        (Merge (Wing "Alpha") (Wing "Beta"))
        (Merge (Wing "Delta") (Wing "Gamma"))
        "SuperWing"
    , ShuffleFormation "Alpha Wing"
    ]
