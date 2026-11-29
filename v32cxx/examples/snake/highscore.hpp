#pragma once
// highscore.hpp: HighScore, the best score, kept on the memory card between sessions.
//
// Card layout, in words, counted from the end of the card's 20-word signature:
//     0  magic number (says "a Snake record, format 1")
//     1  the best score
//     2  best XOR magic (a checksum: a damaged record fails it and is ignored)
// The signature is what marks the card as ours.  A card with another game's signature is
// never touched; a blank card is claimed (our signature written) on the first save.

#include <v32/memcard.hpp>

enum RecordLayout { RecordMagic = 0x534E4B31, RecordWords = 3 };   // "SNK1"

int snakeSignature[20] = "V32CXX SNAKE";        // the text, then zeros up to 20 words

class HighScore {
public:
    int best;                  // the best score known: 0 until a record is loaded or beaten

    HighScore() : best(0) {}

    // Reads the record, if there is a card, it is ours and the record is intact.
    // Returns true when a record was found.
    bool load() {
        v32::MemoryCard card(snakeSignature);
        int record[RecordWords];
        if (!card.load(record, 0, RecordWords)) return false;       // no card, or not our card
        if (record[0] != RecordMagic) return false;
        if (record[2] != (record[1] ^ RecordMagic)) return false;   // damaged
        best = record[1];
        return true;
    }

    // Offers a finished game's score.  A new best is remembered and saved; returns true for it.
    bool submit(int score) {
        if (score <= best) return false;
        best = score;
        save();
        return true;
    }

private:
    void save() {
        v32::MemoryCard card(snakeSignature);
        if (!card.claim()) return;            // no card, or another game's: leave it alone
        int record[RecordWords];
        record[0] = RecordMagic;
        record[1] = best;
        record[2] = best ^ RecordMagic;
        card.save(record, 0, RecordWords);
    }
};
