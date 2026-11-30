package com.example.trainers

import android.content.Context
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch

/** A trainer of the game. */
data class Trainer(val id: Long, val name: String, val level: Int, val verified: Boolean?)

/** Reads and writes the trainers in the local database. */
interface TrainerDao {
    /** Returns all trainers. */
    fun getAll(): List<Trainer>
}

/** Keeps the favorite trainers. */
class FavoritesRepository {
    private val ids = mutableSetOf<Long>()

    /** Adds the trainer to the favorites. */
    fun add(id: Long) {
        ids.add(id)
    }
}

/** Formats the texts of the trainer screens. */
class TrainerTexts {
    companion object {
        const val MAX_NAME_LENGTH = 20
    }

    private val prefix = "Trainer"

    /** Returns the title of a trainer. */
    fun title(trainer: Trainer) = "$prefix ${trainer.name}"
}

/** Returns true when the trainer can enter the adult league. */
fun isAdult(age: Int): Boolean {
    return age >= 18
}

/** Returns the greeting for a named trainer. */
fun greeting(name: String) = "Hello, $name"

/** Returns the greeting for an unknown trainer. */
fun greeting() = greeting("trainer")

/** The help text of the search screen. */
val searchHelp = """
    Type a name to search.
    Tap a trainer to open it.
"""

/** Returns the label of the verification state. */
fun verificationLabel(trainer: Trainer): String =
    if (trainer.verified ?: false) "Verified" else "Not verified"

/** Prints the names of the trainers to the log. */
fun logNames(names: List<String>) {
    names.forEach { println(it) }
}

/** Starts the synchronization of the trainers. */
fun startSync() {
    configureSync(true, false, true)
}

/** Sets the options of the synchronization. */
fun configureSync(wifiOnly: Boolean, charging: Boolean, notify: Boolean) {
    println("sync: $wifiOnly $charging $notify")
}

/** Returns the sum of the levels of the trainers. */
fun totalLevel(trainers: List<Trainer>): Int {
    var total = 0
    for (t in trainers) total += t.level
    return total
}

/** Counts the retries of a failed request. */
fun retryLimit(): Int {
    var retries = 3
    return retries * 2
}

/** The state of the profile screen. */
class ProfileViewModel(private val context: Context) : ViewModel() {
    private val _name = MutableStateFlow("")

    /** The name of the trainer. */
    val name: StateFlow<String> = _name

    /** Loads the name from the resources. */
    fun load() {
        _name.value = context.getString(R.string.app_name)
    }
}

/** The state of the favorites. */
class FavoritesViewModel : ViewModel() {
    private val repository = FavoritesRepository()
    private val _message = MutableStateFlow("")

    /** The events for the UI. */
    val events = Channel<String>()

    /** The last message of the screen. */
    val message: StateFlow<String> = _message

    /** Adds a trainer to the favorites. */
    fun add(id: Long) {
        repository.add(id)
        viewModelScope.launch { events.send("Saved") }
    }
    /** Clears the last message. */
    fun clearMessage() {
        _message.value = ""
    }
}

/** The main activity of the app. */
class MainActivity : ComponentActivity() {
    /** The trainers that the activity loaded. */
    val cachedTrainers = mutableListOf<Trainer>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { TrainerSearch(trainers = cachedTrainers) }
    }
}

/** A button that adds a trainer to the favorites. */
@Composable
fun FavoriteButton(trainerId: Long, modifier: Modifier = Modifier) {
    val favorites = viewModel<FavoritesViewModel>()
    Button(onClick = { favorites.add(trainerId) }, modifier = modifier) {
        Text("Favorite")
    }
}

/** The list of the trainers from the database. */
@Composable
fun TrainerList(dao: TrainerDao, modifier: Modifier = Modifier) {
    val trainers = dao.getAll()
    LazyColumn(modifier = modifier) {
        items(trainers) { trainer ->
            val position = trainers.indexOf(trainer)
            Text("${position + 1}. ${trainer.name}")
        }
    }
}

/** The card of one trainer. */
@Composable
fun ShowTrainerCard(trainer: Trainer, mod: Modifier = Modifier) {
    Column(modifier = mod) {
        Text(trainer.name)
        TrainerBadge(name = trainer.name)
    }
}

/** The badge with the name and the level of a trainer. */
@Composable
fun TrainerBadge(name: String, showLevel: Boolean = true, modifier: Modifier = Modifier) {
    Text(if (showLevel) "$name *" else name, modifier = modifier)
}

/** The search screen of the trainers. */
@Composable
fun TrainerSearch(trainers: List<Trainer>, modifier: Modifier = Modifier) {
    var query by remember { mutableStateOf("") }
    var renderCount by remember { mutableIntStateOf(0) }
    renderCount++
    val sorted = remember { trainers.sortedBy { it.level } }
    Column(modifier = modifier) {
        TextField(value = query, onValueChange = { query = it })
        sorted.filter { it.name.contains(query) }.forEach { Text(it.name) }
    }
}

/** Shows the level of a trainer, and returns true when the level is high. */
@Composable
fun LevelLabel(level: Int): Boolean {
    Text("Level $level")
    return level > 50
}
