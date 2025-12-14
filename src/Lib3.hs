{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE ScopedTypeVariables #-}
module Lib3(
    emptyState, State(..), execute, load, save, storageOpLoop, StorageOp, Parser(..), parseCommand) where

import qualified Lib1
import qualified Lib2

import Control.Concurrent.STM.TVar(TVar, readTVar, writeTVar, readTVarIO)
import Control.Concurrent (Chan, readChan, writeChan, newChan)
import Control.Concurrent.STM (atomically)
import Control.Applicative (Alternative(..))
import Control.Exception (catch, IOException)
import System.IO (openFile, hGetContents, hPutStr, hClose, IOMode(..))

--------------------------------------------------------------------------------
-- Parser with Functor, Applicative, Alternative (NO Monad)
--------------------------------------------------------------------------------

newtype Parser a = Parser {
    runParser :: String -> Either String (a, String)
}

instance Functor Parser where
  fmap f (Parser p) = Parser $ \inp -> case p inp of
    Right (a, rest) -> Right (f a, rest)
    Left e -> Left e

instance Applicative Parser where
  pure a = Parser $ \inp -> Right (a, inp)
  Parser pf <*> Parser pa = Parser $ \inp -> case pf inp of
    Right (f, rest1) -> case pa rest1 of
      Right (a, rest2) -> Right (f a, rest2)
      Left e -> Left e
    Left e -> Left e

instance Alternative Parser where
  empty = Parser $ \_ -> Left "empty"
  Parser p1 <|> Parser p2 = Parser $ \inp -> case p1 inp of
    Left _ -> p2 inp
    r -> r

--------------------------------------------------------------------------------
-- Primitive parsers (using <$>, <*>, <|>, many, some)
--------------------------------------------------------------------------------

satisfy :: (Char -> Bool) -> Parser Char
satisfy f = Parser $ \inp -> case inp of
  (c:cs) | f c -> Right (c, cs)
  _ -> Left "Unexpected end or char"

char :: Char -> Parser Char
char c = satisfy (== c)

token :: String -> Parser String
token t = Parser $ \inp ->
  if t == take (length t) inp
    then Right (t, drop (length t) inp)
    else Left ("Expected '" ++ t ++ "'")

-- <ws> ::= " "+
ws1 :: Parser String
ws1 = some (char ' ')

-- <digit> ::= "0" | "1" | ... | "9"
digit :: Parser Char
digit = satisfy (\c -> c >= '0' && c <= '9')

-- <integer> ::= <digit>+
integer :: Parser Int
integer = read <$> some digit

-- <string> ::= '"' <string_content> '"'
quotedString :: Parser String
quotedString = char '"' *> many (satisfy (/= '"')) <* char '"'

--------------------------------------------------------------------------------
-- Formation parsers (recursive, using <$>, <*>, <|>)
--------------------------------------------------------------------------------

-- <formation> ::= <merge> | <wing> | <jet>
parseFormation :: Parser Lib1.Formation
parseFormation = parseMerge <|> parseWing <|> parseJet

-- <jet> ::= "jet" <ws> <string>
parseJet :: Parser Lib1.Formation
parseJet = Lib1.SingleJet <$> (token "jet" *> ws1 *> quotedString)

-- <wing> ::= "wing" <ws> <string>
parseWing :: Parser Lib1.Formation
parseWing = Lib1.Wing <$> (token "wing" *> ws1 *> quotedString)

-- <merge> ::= "merge" <ws> <formation> <ws> "and" <ws> <formation>
parseMerge :: Parser Lib1.Formation
parseMerge = 
  (\_ _ f1 _ _ _ f2 -> Lib1.Merge f1 f2) 
    <$> token "merge" 
    <*> ws1 
    <*> parseFormation 
    <*> ws1 
    <*> token "and" 
    <*> ws1 
    <*> parseFormation

--------------------------------------------------------------------------------
-- Command parsers (using <$>, <*>, <|>)
--------------------------------------------------------------------------------

-- BNF: <dump_command> ::= "dump" <ws> "examples"
parseDumpExamples :: Parser Lib1.Command
parseDumpExamples = 
  Lib1.Dump Lib1.Examples <$ (token "dump" *> ws1 *> token "examples")

-- BNF: <create_formation> ::= "create" <ws> "formation" <ws> <string> <ws> <string> <ws> <integer>
parseCreateFormation :: Parser Lib1.Command
parseCreateFormation = 
  (\_ _ _ _ name _ typ _ n -> Lib1.CreateFormation name typ n)
    <$> token "create" 
    <*> ws1 
    <*> token "formation" 
    <*> ws1 
    <*> quotedString 
    <*> ws1 
    <*> quotedString 
    <*> ws1 
    <*> integer

-- BNF: <inspect_formation> ::= "inspect" <ws> "formation" <ws> <formation>
parseInspectFormation :: Parser Lib1.Command
parseInspectFormation = 
  Lib1.InspectFormation 
    <$> (token "inspect" *> ws1 *> token "formation" *> ws1 *> parseFormation)

-- BNF: <merge_formations> ::= "merge" <ws> <formation> <ws> "and" <ws> <formation> <ws> "to" <ws> <string>
parseMergeFormations :: Parser Lib1.Command
parseMergeFormations = 
  (\_ _ f1 _ _ _ f2 _ _ _ name -> Lib1.MergeFormations f1 f2 name)
    <$> token "merge" 
    <*> ws1 
    <*> parseFormation 
    <*> ws1 
    <*> token "and" 
    <*> ws1 
    <*> parseFormation 
    <*> ws1 
    <*> token "to" 
    <*> ws1 
    <*> quotedString

-- BNF: <shuffle_formation> ::= "shuffle" <ws> "formation" <ws> <string>
parseShuffleFormation :: Parser Lib1.Command
parseShuffleFormation = 
  Lib1.ShuffleFormation 
    <$> (token "shuffle" *> ws1 *> token "formation" *> ws1 *> quotedString)

-- <command> ::= <dump_command> | <create_formation> | <inspect_formation> | <merge_formations> | <shuffle_formation>
parseCommand :: Parser Lib1.Command
parseCommand = 
  parseDumpExamples 
    <|> parseCreateFormation 
    <|> parseInspectFormation 
    <|> parseMergeFormations 
    <|> parseShuffleFormation

--------------------------------------------------------------------------------
-- State: formations tracking
--------------------------------------------------------------------------------

data FormationRecord = FormationRecord
  { frName :: String
  , frType :: String
  , frUnits :: Int
  } deriving (Show, Eq)

newtype State = State [(String, FormationRecord)]
  deriving Show

emptyState :: State
emptyState = State []

-- Pure domain functions
addFormation :: String -> String -> Int -> State -> State
addFormation name typ units (State formations) = 
  let newRec = FormationRecord name typ units
      filtered = filter ((/= name) . fst) formations
  in State $ (name, newRec) : filtered

mergeFormations :: Lib1.Formation -> Lib1.Formation -> String -> State -> (State, String)
mergeFormations f1 f2 newName (State formations) =
  let description = "Merged formation: " ++ show f1 ++ " + " ++ show f2
      newRec = FormationRecord newName "Merged" 0
      filtered = filter ((/= newName) . fst) formations
  in (State $ (newName, newRec) : filtered, description)

shuffleFormation :: String -> State -> (State, String)
shuffleFormation name (State formations) = 
  case lookup name formations of
    Nothing -> (State formations, "Formation '" ++ name ++ "' not found")
    Just rec -> 
      let shuffled = rec { frType = frType rec ++ " (shuffled)" }
          filtered = filter ((/= name) . fst) formations
      in (State $ (name, shuffled) : filtered, "Shuffled formation: " ++ name)

inspectFormation :: Lib1.Formation -> State -> String
inspectFormation f (State _) = 
  "Formation: " ++ show f

viewState :: State -> String
viewState (State formations) = 
  if null formations
    then "No formations registered."
    else unlines $ "Registered formations:" : map showFormation (map snd formations)
  where
    showFormation (FormationRecord n t u) = 
      "  " ++ n ++ " (" ++ t ++ ", " ++ show u ++ " units)"

--------------------------------------------------------------------------------
-- Execute: domain logic with single atomically call
--------------------------------------------------------------------------------

execute :: TVar State -> Lib1.Command -> IO ()
execute stateVar cmd = case cmd of
  Lib1.Dump Lib1.Examples -> do
    putStrLn "Examples:"
    mapM_ (putStrLn . ("  " ++) . Lib2.toCliCommand) Lib1.examples
  
  Lib1.CreateFormation name typ units -> do
    atomically $ do
      st <- readTVar stateVar
      writeTVar stateVar (addFormation name typ units st)
    putStrLn $ "Created formation: " ++ name
  
  Lib1.InspectFormation f -> do
    st <- readTVarIO stateVar
    putStrLn $ inspectFormation f st
    putStrLn $ viewState st
  
  Lib1.MergeFormations f1 f2 newName -> do
    (newState, msg) <- atomically $ do
      st <- readTVar stateVar
      let (newSt, message) = mergeFormations f1 f2 newName st
      writeTVar stateVar newSt
      return (newSt, message)
    putStrLn msg
  
  Lib1.ShuffleFormation name -> do
    (newState, msg) <- atomically $ do
      st <- readTVar stateVar
      let (newSt, message) = shuffleFormation name st
      writeTVar stateVar newSt
      return (newSt, message)
    putStrLn msg

--------------------------------------------------------------------------------
-- Storage: state persistence via CLI commands
--------------------------------------------------------------------------------

data StorageOp = Save String (Chan ()) | Load (Chan String)

storageOpLoop :: Chan StorageOp -> IO ()
storageOpLoop chan = do
  op <- readChan chan
  case op of
    Save content replyChan -> do
      handle <- openFile "state.txt" WriteMode
      hPutStr handle content
      hClose handle
      writeChan replyChan ()
    Load replyChan -> do
      result <- safeReadFile "state.txt"
      writeChan replyChan result
  storageOpLoop chan

safeReadFile :: FilePath -> IO String
safeReadFile path = do
  handle <- openFile path ReadMode
  content <- hGetContents handle
  _ <- length content `seq` return ()
  hClose handle
  return content
  `catch` (\(_ :: IOException) -> return "")

-- Convert state to CLI command list
stateToCommands :: State -> [String]
stateToCommands (State formations) = 
  map formationToCommand (map snd formations)
  where
    formationToCommand (FormationRecord name typ units) =
      Lib2.toCliCommand (Lib1.CreateFormation name typ units)

-- Save state to file
save :: Chan StorageOp -> TVar State -> IO (Either String ())
save chan stateVar = do
  st <- readTVarIO stateVar
  let commands = stateToCommands st
  let content = unlines commands
  replyChan <- newChan
  writeChan chan (Save content replyChan)
  readChan replyChan
  return $ Right ()

-- Load state from file
load :: Chan StorageOp -> TVar State -> IO (Either String ())
load chan stateVar = do
  replyChan <- newChan
  writeChan chan (Load replyChan)
  content <- readChan replyChan
  case parseAndApply content of
    Left e -> return $ Left e
    Right st -> do
      atomically $ writeTVar stateVar st
      return $ Right ()
  where
    parseAndApply :: String -> Either String State
    parseAndApply content = 
      let lns = filter (not . null) $ lines content
      in foldl applyCommand (Right emptyState) lns
    
    applyCommand :: Either String State -> String -> Either String State
    applyCommand (Left e) _ = Left e
    applyCommand (Right st) line = 
      case runParser parseCommand line of
        Left e -> Left $ "Parse error: " ++ e
        Right (cmd, _) -> Right $ applyCommandToState cmd st
    
    applyCommandToState :: Lib1.Command -> State -> State
    applyCommandToState (Lib1.CreateFormation name typ units) st = 
      addFormation name typ units st
    applyCommandToState (Lib1.MergeFormations f1 f2 newName) st = 
      fst $ mergeFormations f1 f2 newName st
    applyCommandToState (Lib1.ShuffleFormation name) st = 
      fst $ shuffleFormation name st
    applyCommandToState _ st = st
