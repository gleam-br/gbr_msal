//// Cliente agnostico server-side para Microsoft Graph API (`/v1.0/me` e
//// `/v1.0/me/memberOf`), sem regras de negocio especificas de dominio.

import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/option.{type Option, None}
import gleam/result

/// Porta funcional de transporte HTTP GET (url, headers) -> #(status, body).
pub type HttpGetPort =
  fn(String, List(#(String, String))) -> Result(#(Int, String), String)

/// Perfil basico retornado por `/v1.0/me`.
pub type GraphUser {
  GraphUser(
    display_name: String,
    mail: Option(String),
    office_location: Option(String),
    user_principal_name: Option(String),
  )
}

/// Grupo retornado por `/v1.0/me/memberOf`.
pub type GraphGroup {
  GraphGroup(display_name: String, description: Option(String))
}

/// Perfil combinado de usuario e grupos no Microsoft Graph.
pub type GraphProfile {
  GraphProfile(
    display_name: String,
    mail: Option(String),
    office_location: Option(String),
    user_principal_name: Option(String),
    groups: List(GraphGroup),
  )
}

/// Erros tipados da integracao Microsoft Graph.
pub type GraphError {
  GraphTransportError(String)
  GraphHttpError(Int, String)
  GraphDecodeError(String)
}

const me_url = "https://graph.microsoft.com/v1.0/me"

const member_of_url =
  "https://graph.microsoft.com/v1.0/me/memberOf/microsoft.graph.group?$select=displayName,description"

/// Busca usuario e grupos no Microsoft Graph usando `access_token` Bearer.
pub fn fetch_user_and_groups(
  access_token: String,
  http_get: HttpGetPort,
) -> Result(GraphProfile, GraphError) {
  let headers = [#("Authorization", "Bearer " <> access_token)]
  use me_body <- result.try(get_ok_body(me_url, headers, http_get))
  use user <- result.try(decode_user(me_body))
  use grp_body <- result.try(get_ok_body(member_of_url, headers, http_get))
  use groups <- result.map(decode_groups(grp_body))

  GraphProfile(
    display_name: user.display_name,
    mail: user.mail,
    office_location: user.office_location,
    user_principal_name: user.user_principal_name,
    groups: groups,
  )
}

fn get_ok_body(
  url: String,
  headers: List(#(String, String)),
  http_get: HttpGetPort,
) -> Result(String, GraphError) {
  use #(status, body) <- result.try(
    http_get(url, headers) |> result.map_error(GraphTransportError),
  )
  case status {
    200 -> Ok(body)
    code -> Error(GraphHttpError(code, "HTTP " <> int.to_string(code)))
  }
}

fn decode_user(raw: String) -> Result(GraphUser, GraphError) {
  let decoder = {
    use display_name <- decode.field("displayName", decode.string)
    use mail <- decode.optional_field(
      "mail",
      None,
      decode.optional(decode.string),
    )
    use office_location <- decode.optional_field(
      "officeLocation",
      None,
      decode.optional(decode.string),
    )
    use user_principal_name <- decode.optional_field(
      "userPrincipalName",
      None,
      decode.optional(decode.string),
    )
    decode.success(GraphUser(
      display_name:,
      mail:,
      office_location:,
      user_principal_name:,
    ))
  }

  json.parse(raw, decoder)
  |> result.map_error(fn(_) { GraphDecodeError("Invalid /me payload") })
}

fn decode_groups(raw: String) -> Result(List(GraphGroup), GraphError) {
  let group_decoder = {
    use display_name <- decode.field("displayName", decode.string)
    use description <- decode.optional_field(
      "description",
      None,
      decode.optional(decode.string),
    )
    decode.success(GraphGroup(display_name:, description:))
  }
  let wrapper_decoder = decode.at(["value"], decode.list(group_decoder))

  json.parse(raw, wrapper_decoder)
  |> result.map_error(fn(_) { GraphDecodeError("Invalid /memberOf payload") })
}
