//// BDD Red Phase -> Green — [BDD-0001 / EARS-0001 REQ-0001-08..10]

import gbr/msal/graph
import gleeunit
import gleeunit/should

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn graph_fetch_user_and_groups_success_test() {
  let http_stub = fn(url, _headers) {
    case url {
      "https://graph.microsoft.com/v1.0/me" ->
        Ok(#(
          200,
          "{\"displayName\":\"Paulo Sales\",\"mail\":\"p@horus.br\","
            <> "\"officeLocation\":\"GTSUP\",\"userPrincipalName\":\"p@h\"}",
        ))
      _ ->
        Ok(#(
          200,
          "{\"value\":[{\"displayName\":\"GRP_ADM\","
            <> "\"description\":\"TechnologyID_SSP[1,2]\"}]}",
        ))
    }
  }

  let profile =
    graph.fetch_user_and_groups("fake-token", http_stub)
    |> should.be_ok()

  profile.display_name
  |> should.equal("Paulo Sales")
}

pub fn graph_unauthorized_returns_typed_error_test() {
  let http_stub = fn(_url, _headers) { Ok(#(401, "Unauthorized")) }

  case graph.fetch_user_and_groups("bad-token", http_stub) {
    Error(graph.GraphHttpError(401, _)) -> Nil
    _other -> should.fail()
  }
}
