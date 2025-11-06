{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wno-orphans #-}
module Lib2(
    parseCommand
    , ToCliCommand(..)
    , process) where

import qualified Lib1

type ErrorMsg = String
type Parser a = String -> Either ErrorMsg (a, String)

-- | Parses user's input.
-- The function must be implemented and must have tests.
parseCommand :: Parser Lib1.Command
parseCommand =
  orElse parseDumpExamples $
  orElse parseCreateFormation $
  orElse parseInspectFormation $
  orElse parseMergeFormations $
  parseShuffleFormation

process :: Lib1.Command -> [String]
process (Lib1.Dump Lib1.Examples) = "Examples:" : map toCliCommand Lib1.examples
process c = ["Parsed as " ++ show c]

class ToCliCommand a where
  toCliCommand :: a -> String

-- | You have to make your Command an instance of ToCliCommand class.
-- Please remove all custom Show instances of Command ADT and
-- use "deriving Show" only.
instance ToCliCommand Lib1.Command where
  toCliCommand :: Lib1.Command -> String
  toCliCommand (Lib1.Dump Lib1.Examples) = "dump examples"
  toCliCommand (Lib1.CreateFormation name typ n) =
    unwords ["create","formation", q name, q typ, show n]
  toCliCommand (Lib1.InspectFormation f) =
    unwords ["inspect","formation", toCliFormation f]
  toCliCommand (Lib1.MergeFormations f1 f2 newName) =
    unwords ["merge", toCliFormation f1, "and", toCliFormation f2, "to", q newName]
  toCliCommand (Lib1.ShuffleFormation name) =
    unwords ["shuffle","formation", q name]

-- Helper pretty-printer for formations (mirrors the parser/BNF)
toCliFormation :: Lib1.Formation -> String
toCliFormation (Lib1.SingleJet s) = unwords ["jet", q s]
toCliFormation (Lib1.Wing s)      = unwords ["wing", q s]
toCliFormation (Lib1.Merge a b)   = unwords ["merge", toCliFormation a, "and", toCliFormation b]

q :: String -> String
q s = '"' : s ++ "\""

-- | You have to make your Command an instance of Eq class.
-- Usage of "deriving Eq" is forbidden.
instance Eq Lib1.Command where
  (==) :: Lib1.Command -> Lib1.Command -> Bool
  Lib1.Dump Lib1.Examples == Lib1.Dump Lib1.Examples = True
  Lib1.CreateFormation n1 t1 k1 == Lib1.CreateFormation n2 t2 k2 = n1 == n2 && t1 == t2 && k1 == k2
  Lib1.InspectFormation f1 == Lib1.InspectFormation f2 = eqFormation f1 f2
  Lib1.MergeFormations a1 b1 nm1 == Lib1.MergeFormations a2 b2 nm2 = eqFormation a1 a2 && eqFormation b1 b2 && nm1 == nm2
  Lib1.ShuffleFormation n1 == Lib1.ShuffleFormation n2 = n1 == n2
  _ == _ = False

eqFormation :: Lib1.Formation -> Lib1.Formation -> Bool
eqFormation (Lib1.SingleJet a) (Lib1.SingleJet b) = a == b
eqFormation (Lib1.Wing a) (Lib1.Wing b) = a == b
eqFormation (Lib1.Merge a1 b1) (Lib1.Merge a2 b2) = eqFormation a1 a2 && eqFormation b1 b2
eqFormation _ _ = False

--------------------------------------------------------------------------------
-- Simple parser combinators (no monads/applicatives), symmetric to BNF
--------------------------------------------------------------------------------

-- Combine: try p, if fails try q
orElse :: Parser a -> Parser a -> Parser a
orElse p q = \inp -> case p inp of
  Left _  -> q inp
  r       -> r

-- Map parsed value
pmap :: (a -> b) -> Parser a -> Parser b
pmap f p = \inp -> case p inp of
  Right (a, rest) -> Right (f a, rest)
  Left e          -> Left e

and2 :: Parser a -> Parser b -> Parser (a, b)
and2 pa pb = \inp -> case pa inp of
  Right (a, rest1) -> case pb rest1 of
    Right (b, rest2) -> Right ((a,b), rest2)
    Left e -> Left e
  Left e -> Left e

and3 :: Parser a -> Parser b -> Parser c -> Parser (a, b, c)
and3 pa pb pc = pmap re_assoc $ and2 (and2 pa pb) pc
  where re_assoc ((a,b),c) = (a,b,c)

and4 :: Parser a -> Parser b -> Parser c -> Parser d -> Parser (a, b, c, d)
and4 pa pb pc pd = pmap re_assoc $ and2 (and3 pa pb pc) pd
  where re_assoc ((a,b,c),d) = (a,b,c,d)

-- primitives
satisfy :: (Char -> Bool) -> Parser Char
satisfy f = \inp -> case inp of
  (c:cs) | f(c) -> Right (c, cs)
  _             -> Left "Unexpected end or char"

char :: Char -> Parser Char
char c = satisfy (== c)

token :: String -> Parser String
token t = \inp ->
  if t == take (length t) inp
    then Right (t, drop (length t) inp)
    else Left ("Expected '" ++ t ++ "'")

-- exactly one ASCII space per BNF; we'll accept one or more
ws1 :: Parser String
ws1 = \inp -> case span (== ' ') inp of
  ("", _) -> Left "Expected space"
  (spaces, rest) -> Right (spaces, rest)

-- optional spaces
ws0 :: Parser String
ws0 = \inp -> let (spaces, rest) = span (== ' ') inp in Right (spaces, rest)

digit :: Parser Char
digit = satisfy (\c -> c >= '0' && c <= '9')

integer :: Parser Int
integer = \inp -> case someDigits inp of
  ("", _)    -> Left "Expected integer"
  (ds, rest)  -> Right (read ds, rest)
  where
    someDigits s = span (\c -> c >= '0' && c <= '9') s

quotedString :: Parser String
quotedString = \inp -> do
  case char '"' inp of
    Left e -> Left e
    Right (_, rest1) -> let (content, rest2) = span (/= '"') rest1 in
      case rest2 of
        ('"':rest3) -> Right (content, rest3)
        _            -> Left "Unterminated string literal"

-- High-level: formations ------------------------------------------------------

-- BNF:
-- <formation> ::= <merge> | <wing> | <jet>
-- <merge> ::= "merge" <ws> <formation> <ws> "and" <ws> <formation>
-- <wing> ::= "wing" <ws> <string>
-- <jet> ::= "jet" <ws> <string>
parseFormation :: Parser Lib1.Formation
parseFormation = orElse parseMerge $ orElse parseWing parseJet
  where
    parseJet :: Parser Lib1.Formation
    parseJet = \inp -> do
      case and3 (token "jet") ws1 quotedString inp of
        Right ((_,_,name), rest) -> Right (Lib1.SingleJet name, rest)
        Left e -> Left e

    parseWing :: Parser Lib1.Formation
    parseWing = \inp -> do
      case and3 (token "wing") ws1 quotedString inp of
        Right ((_,_,name), rest) -> Right (Lib1.Wing name, rest)
        Left e -> Left e

    parseMerge :: Parser Lib1.Formation
    parseMerge = \inp -> do
      case and4 (token "merge") ws1 parseFormation (p_after parseFormation) inp of
        Right ((_, _, f1, f2), rest) -> Right (Lib1.Merge f1 f2, rest)
        Left e -> Left e
      where
        p_after :: Parser a -> Parser a
        p_after p = \s -> case and3 ws1 (token "and") ws1 s of
          Right (_, restAfterAnd) -> p restAfterAnd
          Left e -> Left e

-- Commands -------------------------------------------------------------------

-- BNF: <dump_command> ::= "dump" <ws> "examples"
parseDumpExamples :: Parser Lib1.Command
parseDumpExamples = \inp -> case and3 (token "dump") ws1 (token "examples") inp of
  Right (_, rest) -> Right (Lib1.Dump Lib1.Examples, rest)
  Left e          -> Left e

-- BNF: <create_formation> ::= "create" <ws> "formation" <ws> <string> <ws> <string> <ws> <integer>
parseCreateFormation :: Parser Lib1.Command
parseCreateFormation = \s0 ->
  case and3 (token "create") ws1 (token "formation") s0 of
    Right (_, s1) -> case and2 ws1 quotedString s1 of
      Right ((_, name), s2) -> case and2 ws1 quotedString s2 of
        Right ((_, typ), s3) -> case and2 ws1 integer s3 of
          Right ((_, n), s4) -> Right (Lib1.CreateFormation name typ n, s4)
          Left e -> Left e
        Left e -> Left e
      Left e -> Left e
    Left e -> Left e

-- BNF: <inspect_formation> ::= "inspect" <ws> "formation" <ws> <formation>
parseInspectFormation :: Parser Lib1.Command
parseInspectFormation = \inp -> case and3 (token "inspect") ws1 (token "formation") inp of
  Right (_, rest1) -> case ws1 rest1 of
    Right (_, rest2) -> case parseFormation rest2 of
      Right (f, rest3) -> Right (Lib1.InspectFormation f, rest3)
      Left e -> Left e
    Left e -> Left e
  Left e -> Left e

-- BNF: <merge_formations> ::= "merge" <ws> <formation> <ws> "and" <ws> <formation> <ws> "to" <ws> <string>
parseMergeFormations :: Parser Lib1.Command
parseMergeFormations = \inp -> case and2 (token "merge") ws1 inp of
  Right (_, rest1) -> case parseFormation rest1 of
    Right (f1, rest2) -> case and3 ws1 (token "and") ws1 rest2 of
      Right (_, rest3) -> case parseFormation rest3 of
        Right (f2, rest4) -> case and3 ws1 (token "to") ws1 rest4 of
          Right (_, rest5) -> case quotedString rest5 of
            Right (newName, rest6) -> Right (Lib1.MergeFormations f1 f2 newName, rest6)
            Left e -> Left e
          Left e -> Left e
        Left e -> Left e
      Left e -> Left e
    Left e -> Left e
  Left e -> Left e

-- BNF: <shuffle_formation> ::= "shuffle" <ws> "formation" <ws> <string>
parseShuffleFormation :: Parser Lib1.Command
parseShuffleFormation = \inp -> case and3 (token "shuffle") ws1 (token "formation") inp of
  Right (_, rest1) -> case ws1 rest1 of
    Right (_, rest2) -> case quotedString rest2 of
      Right (name, rest3) -> Right (Lib1.ShuffleFormation name, rest3)
      Left e -> Left e
    Left e -> Left e
  Left e -> Left e

