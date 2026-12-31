extends RefCounted
## What the guard says: for each moment several ways to say it, each a list of lines. A polite old
## host who comes apart. He never says what a blow asks for, nor how one lives through it.

## No line is longer than this many letters.
const LONGEST := 70

const WORDS := {
	# Before the first blow, to whoever has no light to stand behind.
	"first": [["A guest. How late you are. How late you will be."],
		["Come in. Mind the step. It is my last- no. It is yours."],
		["Do sit. Do stay. Everyone who visits me remains."]],
	"burnt again": [["You again? But I swept you up."],
		["Some guests leave. You only left a stain."],
		["I had just finished airing you out."]],
	"ash": [["Oh. Was that all of you?"],
		["Rest. There. And here is the rest of you."],
		["Such a warm guest. Still warm."]],
	"untouched": [["Not yet, dear."], ["You missed. I will miss you too."], ["Hands to yourself. While you have both."], ["..."]],
	"held": [["...You are still here. That was the end. I ended it."],
		["No. No, no. I buried that blow in you. Where did it go?"]],
	"greeting": [["His light. My brother still hides behind the living.", "Then we do it by hand. By all of my hands."],
		["You are borrowed light, dear. And I collect.", "Come. Let me see you out."]],
	# The masks come off.
	"p2": [["You broke my good face. It was the one for company."],
		["Crack. Did you hear? That was me, smiling."],
		["I made this face to be loved. Love it. LOVE i- please."],
		["Careful. It is holding me in. It was holding me in."]],
	"p3": [["Do not stare. This is what is left when the Heart says no."],
		["I was beautiful. We were. Count the arms and say it."],
		["There. Nothing up my sleeves. No sleeves. No skin."],
		["Three of me want you dead. One wants to ask your name."]],
	"p4": [["Did you read it? RUN. I left that word for you."],
		["I was over. I got over it."],
		["The end and I have met. It would not have me."]],
	"p4 again": [["You did not even smile this time."],
		["Twice buried. The ground keeps giving me back."],
		["You knew. You hoped anyway. I heard it beating."],
		["Did you reach for it again? So did I. Look at me."]],
	# What he does to the game.
	"squeeze": [["A small room. Six sides and a lid."],
		["Come closer. Closer. The walls insist."],
		["I have a quiet place for you. It fits. It will fit."]],
	"break": [["You keep looking at those little bars. Here. Hold them."],
		["Your life is up there? In that corner? How easy to reach."],
		["There is glass between us. Let me see to it."]],
	"toll": [["You are so proud of what you took from me."],
		["That is my life you have been counting. It has an edge."],
		["You opened me up. Look what falls out."]],
	"downhill": [["Everything goes down in the end. Come down."],
		["The floor is tired of you too."],
		["Lean on me. Lean. The wall wants a word with you."]],
	"slam": [["...Too hard."],
		["Ow. No. One of us said ow."],
		["...The wall went first. Remember it fondly."]],
	"twelve": [["The late hours are kind. Nothing more can happen to them."],
		["Listen. My time is up. Up there. Now it comes down."],
		["Do you hear it? That is not your heart. It was."]],
	"recall": [["You stood here. And here. You keep leaving yourself behind."],
		["I kept your places warm. Hot. I kept them hot."],
		["These spots are taken. You died in them."]],
	"rewind": [["No. I did not like that. Live it again."],
		["Go back. Walk it once more. I will walk with you."],
		["What is done is undone. You are what is done."]],
	"splices": [["I saw my life pass before your eyes. Look."],
		["It is all coming back to me. All of it. At once."],
		["You have seen all of it. Then see all of it."]],
	# He falls apart, and someone is left.
	"end face": [["Do not look. Please. I had a face for guests."],
		["...Cold. Who took my face? It was the good one."]],
	"end gate": [["There were two of us at the gate. I only wanted it safe."],
		["We kept the Heart, he and I. I wanted to keep it longer."]],
	"end light": [["You are... still so bright. Is it morning?"],
		["It was heavy. Nobody told me it would be so heavy."]],
	"end last": [["Do not keep it. Do you hear? Do not keep..."],
		["Let it go. I could not. Let it... go."]],
	"end warm": [["A hand. It is warm. I had forgotten they are w..."],
		["You stayed. Nobody stays. Not if I do not make th..."]],
}

## The one who once stood beside him.
const SERAPH := {
	"dome": [["Hold on. I am holding it."]],
	"end": [["Brother. You can put it down now."], ["I am here. I never left the gate."]],
}

## Before the Heart nobody speaks. The hero only thinks, and the thoughts are kind to them.
const HEART := ["You look at the crystal.", "You brought him down. You feel how strong that makes you.", "You are proud. You have every right to be.",
	"He was too weak to hold it. You are not him.", "You see yourself in the crystal. You look even stronger there.",
	"With a hero like you, the world would be a better place.", "It only needs someone to keep it safe."]
const HEART_AGAIN := ["You look at the crystal. It knew you would come back.", "You are stronger than the last time. Anyone can see that.",
	"The one in the crystal smiles. A moment before you do.", "Who else could be trusted with it?"]

## Said under his breath while the fight goes on: a line alone, no face, no box.
const BARKS := {
	"form 1": ["Are you comfortable? You look mortal.", "Mind the floor. There are people under it.", "Guests bring flowers. You will get some.",
		"Stay. Stay. Good. Stay.", "What a lovely heart. I can hear it from here.", "May I take your coat? Your skin? Your coat.",
		"You must stay for the wake.", "I do not bite. That one does. Later."],
	"form 2": ["My mask is slipping. So are you.", "I am beside myself. He says hello.", "Time heals. I took that away from it.",
		"I remember you. I re-member. First I take you apart.", "Do not die yet. Die now. Do not- now.", "Smile. It is coming off anyway.",
		"Pardon the mess. Pardon. I beg you, pardon."],
	"form 3": ["Let me give you a hand. And a hand. And a hand.", "We are all dying to meet you.", "Somebody in here is crying. Your turn.",
		"The eye never closes. I have asked it.", "My brother had your kind face. Had.", "Where did I leave my legs? Where did I leave?",
		"Speak up. There are so many of us."],
	"form 4": ["Is it over? It was over. It is over you.", "Hold still. Hold me. Hold still.", "The Heart beats. It beats me. It beats me.",
		"So hungry. So sorry. So hungry.", "Make it stop. No. Make it stay.", "This hurts us more. It hurts you longer.",
		"I will be the end of me. After you."],
	"hurt": ["Careful. You are spilling.", "That one was from all of us.", "Oh, that will leave a body.", "There, there. Not there. There.",
		"It suits you. Red."],
	"low": ["You look tired. I have a place made up.", "Almost home, dear.", "Your light is going. Shall I get the door?",
		"Shh. This is where you pass. Pass on."],
	"died": ["Stay.", "Rest.", "Mine to keep.", "Good night, guest."],
	"corridor": ["Someone is at the door.", "Wipe your feet. Wipe everything.", "Do not mind the others. They are only late.",
		"Closer. You are nearly late.", "I have been expecting you. I have been. I was."],
	"side": ["Careful with those. They were your life.", "One foot in the grave. Now the other.", "Look, no hands. No. Look. Hands."],
	"fall": ["Down. It is all downhill from birth.", "Do not worry. The ground always catches.", "Falling is easy. Ask an angel."],
}

## He greets whoever comes back word by word; every full stop is a blow.
const STOPS := [["You.", "Came.", "Back."], ["Rest.", "In.", "Pieces."], ["My.", "Late.", "Guest."], ["Long.", "Time.", "Dead."], ["Grave.", "Number.", "%d."]]
## And the line that is cut off, by the form that killed them.
const CUT_OFF := ["I keep the door open. I keep everything. I will keep y-",
	"You left before my face came off. How rude, to die earl-",
	"You saw what is under it. Few people live to regr-",
	"You fell so far the last time. You were nearly at the bott-",
	"We were so close to the end. One of us still i-"]
const STOPS_WON := ["You.", "Ended.", "Me."]
const CUT_OFF_WON := "But nothing stays buried here. Not even a frie-"


## One of several, but not the one it was the last time. "last" remembers across the runs.
static func pick(from: Array, key: String, last: Dictionary) -> Variant:
	var before := int(last.get(key, -1))
	var n := randi() % from.size()
	if n == before:
		n = (n + 1) % from.size()
	last[key] = n
	return from[n]


## His voice comes apart with his body: a letter said twice, a letter lost. Never the first or the
## last one of a word, never in a short one, two words of a line at most.
static func slur(line: String, form: int) -> String:
	if form < 3:
		return line
	var words := line.split(" ")
	var long := range(words.size()).filter(func(i: int) -> bool: return words[i].length() >= 5 and words[i][0] != ".")
	long.shuffle()
	for i: int in long.slice(0, form - 2):
		var word: String = words[i]
		var at := randi_range(1, word.length() - 3)
		if randf() < 0.6:
			words[i] = word.insert(at, word[at] if randf() < 0.6 else word[at] + word[at])
		else:
			words[i] = word.erase(at)
	return " ".join(words)
