#include <array>
#include <cassert>
#include <chrono>
#include <cmath>
#include <iostream>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <vector>
#include <utility>
using namespace std;
using Date = chrono::sys_days;
using KBJU = array<double, 4>;
bool blank(const string& s) {
    return s.find_first_not_of(" \t\r\n") == string::npos;
}
struct User {
    string name, goals, preferences;
    KBJU targets;
    void update(string n, string g, string p, KBJU t) {
        if (blank(n)) throw invalid_argument("name");
        for (double v : t)
            if (!isfinite(v) || v <= 0) throw invalid_argument("target");
        *this = {n, g, p, t};
    }
};
enum class Status { pending, completed, failed };
struct Consultation {
    int owner;
    string dish, question;
    optional<string> answer = nullopt;
    Status status = Status::pending;
    void finish(const string& text) {
        if (status != Status::pending || blank(text))
            throw logic_error("Invalid response");
        answer = text;
        status = Status::completed;
    }
    void fail() {
        if (status != Status::pending) throw logic_error("Closed");
        answer.reset();
        status = Status::failed;
    }
};
struct Estimate {
    KBJU values;
    optional<double> vitaminC;
    string advice;
};
enum class State { selected, identifying, confirming, analyzing,
                   ready, saving, saved, rejected, cancelled };
struct MealDraft {
    int id;
    int author = 0;
    string photo;
    State state = State::selected;
    string name, time, type;
    double mass = 0;
    Estimate portion{};
    MealDraft(int key, string path): id(key), photo(path) {}
    void require(State s) const {
        if (state != s) throw logic_error("Wrong state");
    }
    void recognize() {
        require(State::selected);
        state = State::identifying;
    }
    void identified(string label) {
        require(State::identifying);
        name = label;
        state = blank(name) ? State::rejected : State::confirming;
    }
    void retry(int key, string path) {
        require(State::rejected);
        if (key == id || blank(path)) throw invalid_argument("photo");
        int user = author; *this = MealDraft(key, path); author = user;
    }
    void confirm(string label, double grams, string at, string kind) {
        require(State::confirming);
        if (blank(label) || !isfinite(grams) || grams < 0.01 ||
            grams > 999999.99 || abs(grams * 100 - round(grams * 100)) > 1e-6 ||
            blank(at) || blank(kind)) throw invalid_argument("portion");
        name = label; mass = grams; time = at; type = kind;
        state = State::analyzing;
    }
    void applyEstimate(Estimate e) {
        require(State::analyzing);
        for (auto& v : e.values) {
            if (!isfinite(v) || v < 0) throw invalid_argument("nutrient");
            v *= mass / 100;
        }
        if (e.vitaminC) *e.vitaminC *= mass / 100;
        portion = e;
        state = State::ready;
    }
    void analysisFailed() {
        require(State::analyzing); state = State::confirming;
    }
    void cancel() {
        if (state != State::ready) require(State::confirming);
        state = State::cancelled;
    }
};
struct Meal { int owner, id; Date date; Estimate portion; };
struct DataGateway {
    map<int, User> users;
    map<pair<int,int>, Meal> meals;
    vector<Consultation> history;
    User readProfile(int owner) { return users.at(owner); }
    User writeProfile(int owner, User profile) { return users[owner] = profile; }
    vector<Consultation> listConsultations(int owner, const string& dish) {
        vector<Consultation> result;
        for (const auto& c : history)
            if (c.owner == owner && c.dish == dish) result.push_back(c);
        return result;
    }
    Consultation& createConsultation(int owner, string dish, string question) {
        return history.emplace_back(Consultation{owner, dish, question});
    }
    Consultation writeConsultation(const Consultation& c) { return c; }
    Meal commitMeal(int owner, MealDraft& draft, Date date) {
        if (owner != draft.author) throw invalid_argument("owner");
        auto key = make_pair(owner, draft.id);
        if (meals.contains(key)) return meals.at(key);
        for (const auto& entry : meals)
            if (entry.second.id == draft.id) throw invalid_argument("request_id");
        draft.require(State::ready);
        draft.state = State::saving;
        try {
            Meal m{owner, draft.id, date, draft.portion};
            meals.emplace(key, m);
            draft.state = State::saved;
            return m;
        } catch (...) { draft.state = State::ready; throw; }
    }
    vector<Meal> listMeals(int owner, Date start, Date end) const {
        vector<Meal> result;
        for (const auto& [key, m] : meals)
            if (m.owner == owner && m.date >= start && m.date <= end)
                result.push_back(m);
        return result;
    }
};
struct Context { string preferences; vector<Consultation> history; };
struct AiGateway {
    string reply;
    string identify(const string& photo) { return blank(photo) ? "" : "Каша"; }
    Estimate evaluate(string, string, const User&) {
        return {{113,4,3,17.5}, nullopt, "К каше можно подать несладкий чай."};
    }
    string answer(string, string, const Context&) {
        if (reply == "ERROR") throw runtime_error("API");
        return reply;
    }
};
struct AdviceController {
    DataGateway& db;
    AiGateway& ai;
    int owner;
    Consultation requestAdvice(string dish, string question) {
        if (blank(dish) || blank(question))
            throw invalid_argument("Empty input");
        auto user = db.readProfile(owner);
        auto history = db.listConsultations(owner, dish);
        auto& item = db.createConsultation(owner, dish, question);
        string text;
        try {
            Context ctx{user.preferences, history};
            text = ai.answer(dish, question, ctx);
        } catch (const runtime_error&) { text.clear(); }
        if (blank(text)) item.fail();
        else item.finish(text);
        return db.writeConsultation(item);
    }
};
struct PeriodReport {
    map<Date, KBJU> days;
    KBJU totals{};
    PeriodReport(const vector<Meal>& meals, Date start, Date end) {
        if (start > end) throw invalid_argument("Invalid period");
        for (const auto& m : meals) {
            if (m.date < start || m.date > end) continue;
            auto& row = days[m.date];
            for (size_t i = 0; i < totals.size(); ++i) {
                row[i] += m.portion.values[i];
                totals[i] += m.portion.values[i];
            }
        }
    }
    optional<double> average() const {
        if (days.empty()) return nullopt;
        return totals[0] / days.size();
    }
    KBJU delta(Date date, const KBJU& targets) const {
        auto row = days.at(date);
        for (size_t i = 0; i < row.size(); ++i) row[i] -= targets[i];
        return row;
    }
};
struct ProfileController {
    DataGateway& db;
    int owner;
    User loadProfile() { return db.readProfile(owner); }
    User updateProfile(string name, string goals, string prefs, KBJU targets) {
        auto profile = loadProfile();
        profile.update(name, goals, prefs, targets);
        return db.writeProfile(owner, profile);
    }
};
struct MealController {
    DataGateway& db;
    AiGateway& ai;
    int owner, nextId;
    Date date;
    MealDraft recognize(string photo) {
        MealDraft d(nextId++, photo);
        d.author = owner; d.recognize();
        d.identified(ai.identify(photo));
        return d;
    }
    MealDraft& estimate(MealDraft& d, string name, double mass, string at, string type) {
        d.confirm(name, mass, at, type);
        try {
            auto profile = db.readProfile(owner);
            d.applyEstimate(ai.evaluate(name, d.photo, profile));
        } catch (...) { d.analysisFailed(); throw; }
        return d;
    }
    Meal saveMeal(MealDraft& d) { return db.commitMeal(owner, d, date); }
};
struct DailyTotals { Date date; KBJU actual, deviation; };
struct StatsController {
    DataGateway& db;
    int owner;
    vector<DailyTotals> getStatistics(Date start, Date end) {
        auto meals = db.listMeals(owner, start, end);
        auto profile = db.readProfile(owner);
        PeriodReport report(meals, start, end);
        vector<DailyTotals> result;
        for (const auto& [date, row] : report.days)
            result.push_back({date, row, report.delta(date, profile.targets)});
        return result;
    }
};
int main() {
    using namespace chrono;
    DataGateway db;
    AiGateway ai{"Чай"};
    db.users[101] = {};
    ProfileController profile{db,101};
    profile.updateProfile("Анна","Поддержание веса","", {2000,100,70,250});
    assert(profile.loadProfile().targets[0] == 2000);
    Date start = 2024y/February/28, end = 2024y/March/1;
    MealController mc{db,ai,101,901,start};
    mc.nextId = 900;
    auto sample = mc.recognize("meal.jpg");
    mc.nextId = 901;
    auto confirm = [](MealDraft& d, double mass) {
        d.confirm("Каша", mass, "08:30", "Завтрак");
    };
    for (double mass : {0.0, -1.0, 1.001, 1000000.0, nan("")}) {
        try { confirm(sample, mass); assert(false); }
        catch (const invalid_argument&) { assert(sample.state == State::confirming); }
    }
    for (double mass : {0.01, 999999.99}) {
        auto d = sample; confirm(d, mass); assert(d.state == State::analyzing);
    }
    try { mc.saveMeal(sample); assert(false); }
    catch (const logic_error&) { assert(db.meals.empty()); }
    auto d0 = sample;
    confirm(d0, 200);
    try { d0.applyEstimate({{113,4,-3,17.5},nullopt,""}); assert(false); }
    catch (const invalid_argument&) { d0.analysisFailed(); }
    assert(d0.state == State::confirming);
    confirm(d0, 200);
    d0.applyEstimate({{113,4,3,17.5},0.0,""});
    assert(d0.portion.vitaminC == 0.0);
    try { db.commitMeal(102, d0, start); assert(false); }
    catch (const invalid_argument&) { assert(db.meals.empty()); }
    for (Date date : {start,start,end,start-days{1},end+days{1}}) {
        mc.date = date;
        auto d = mc.recognize("photo.jpg");
        try { mc.estimate(d,"Каша",0,"08:30","Завтрак"); assert(false); }
        catch (const invalid_argument&) { assert(d.state == State::confirming); }
        mc.estimate(d,"Каша",200,"08:30","Завтрак");
        assert((d.portion.values == KBJU{226,8,6,35}));
        assert(!d.portion.vitaminC);
        mc.saveMeal(d); mc.saveMeal(d);
        if (d.id == 901) assert(db.meals.size() == 1);
    }
    assert(db.meals.size() == 5);
    StatsController sc{db,101};
    auto rows = sc.getStatistics(start,end);
    assert(rows.size() == 2 && rows[1].deviation[0] == -1774);
    PeriodReport report(db.listMeals(101,start-days{1},end+days{1}),start,end);
    assert((report.totals == KBJU{678,24,18,105}));
    assert(report.average() == 339);
    assert(!PeriodReport({},start,end).average());
    AdviceController ac{db,ai,101};
    auto item = ac.requestAdvice("Каша","Что подать?");
    assert(item.status == Status::completed);
    try { item.finish("Ещё один ответ"); assert(false); }
    catch (const logic_error&) { assert(item.answer == "Чай"); }
    for (string text : {"", "  ", "ERROR"}) {
        ai.reply = text;
        auto error = ac.requestAdvice("Каша","Как приготовить?");
        assert(error.status == Status::failed && !error.answer);
    }
    try { ac.requestAdvice("Каша"," "); assert(false); }
    catch (const invalid_argument&) { assert(db.history.size() == 4); }
    cout << "UC1-UC4 OK: 226 kcal, total 678 kcal, average 339 kcal\n";
}
